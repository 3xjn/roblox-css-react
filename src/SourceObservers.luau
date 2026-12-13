--!strict
-- Native observer ownership shared by document/window contexts.
local Arrays = require(script.Parent.Arrays)
local Nulls = require(script.Parent.Nulls)
local DomElements = require(script.Parent.DomElements)
type Record = { [string]: any }
local SourceObservers = {}
local function native(value: any): GuiObject?
	if typeof(value) == "Instance" then
		local target = value :: Instance
		if target:IsA("GuiObject") then
			return target
		end
	end
	if type(value) == "table" then
		local ok, mounted = pcall(DomElements.unwrap, value)
		if ok then
			return mounted
		end
		local inst = rawget(value :: { [string]: any }, "_instance")
		if typeof(inst) == "Instance" then
			local instance = inst :: Instance
			if instance:IsA("GuiObject") then
				return instance
			end
		end
	end
	return nil
end
function SourceObservers.create()
	local releases: { [() -> ()]: boolean } = {}
	local destroyed = false
	local function resize(callback: (any, any) -> ()): Record
		local observer: Record = {}
		local observed: { [any]: Record } = {}
		local order: { any } = {}
		local pending: thread? = nil
		local release: () -> ()
		-- Gather the current boxes before invoking user code. A callback
		-- can change layout again, or unobserve a different element.
		local function deliver()
			pending = nil
			local entries = {}
			for _, target in order do
				local state = observed[target]
				if state and state.dirty then
					state.dirty = false
					local entry = state.check()
					if entry then
						table.insert(entries, entry)
					end
				end
			end
			if #entries > 0 then
				callback(Arrays.adopt(entries, #entries), observer)
			end
		end
		local function unobserve(a: any, b: any?)
			local target = if a == observer then b else a
			local state = observed[target]
			if not state then
				return
			end
			observed[target] = nil
			table.remove(order, assert(table.find(order, target)))
			for _, cleanup in state.cleanups do
				cleanup()
			end
			if #order == 0 then
				releases[release] = nil
				if pending then
					task.cancel(pending)
					pending = nil
				end
			end
		end
		local function disconnect()
			for target in table.clone(observed) do
				unobserve(target)
			end
		end
		release = function()
			disconnect()
			releases[release] = nil
		end
		local function observe(a: any, b: any?, c: any?)
			assert(not destroyed, "Observer owner is destroyed")
			local target = if a == observer then b else a
			local options = if a == observer then c else b
			assert(not Nulls.isNullish(target), "Resize target required")
			if observed[target] then
				unobserve(target)
			end
			local box = if type(options) == "table" then options.box else nil
			assert(
				box == nil or box == "content-box" or box == "border-box" or box == "device-pixel-content-box",
				"Unsupported resize box"
			)
			local state: Record = { cleanups = {} }
			observed[target] = state
			table.insert(order, target)
			releases[release] = true
			local request: () -> ()
			table.insert(state.cleanups, function()
				if state.connection then
					(state.connection :: RBXScriptConnection):Disconnect()
					state.connection = nil
				end
			end)
			state.check = function()
				if observed[target] ~= state then
					return nil
				end
				local inst = native(target)
				if inst ~= state.instance then
					if state.connection then
						(state.connection :: RBXScriptConnection):Disconnect()
						state.connection = nil
					end
					state.instance = inst
					if inst then
						state.connection = inst:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
							request()
						end)
					end
				end
				local context: any = DomElements.layoutContext(target)
					or (if type(target) == "table" then rawget(target, "_context") else nil)
				local layout = if context and context.getLayoutBox then context.getLayoutBox() else nil
				local bounds: Record
				if layout then
					bounds = layout
				elseif type(target) == "table" and type(target.getBoundingClientRect) == "function" then
					bounds = (target.getBoundingClientRect :: (any) -> any)(target)
				elseif inst then
					bounds = { x = 0, y = 0, width = inst.AbsoluteSize.X, height = inst.AbsoluteSize.Y }
				else
					return nil
				end
				local width, height =
					if layout then layout.contentWidth else bounds.width,
					if layout then layout.contentHeight else bounds.height
				local selectedWidth, selectedHeight =
					if box == "border-box" then bounds.width else width,
					if box == "border-box" then bounds.height else height
				if state.width == selectedWidth and state.height == selectedHeight then
					return nil
				end
				state.width, state.height = selectedWidth, selectedHeight
				local content = { inlineSize = width, blockSize = height }
				local border = { inlineSize = bounds.width, blockSize = bounds.height }
				local x, y = DomElements.contentOrigin(target, layout)
				return {
					target = target,
					contentRect = {
						x = x,
						y = y,
						left = x,
						top = y,
						right = x + width,
						bottom = y + height,
						width = width,
						height = height,
					},
					contentBoxSize = Arrays.adopt({ content }, 1),
					borderBoxSize = Arrays.adopt({ border }, 1),
					devicePixelContentBoxSize = Arrays.adopt({ content }, 1),
				}
			end
			request = function()
				if observed[target] ~= state then
					return
				end
				state.dirty = true
				if not pending then
					pending = task.defer(deliver)
				end
			end
			local context = DomElements.layoutContext(target)
			if context and context.subscribeScene then
				table.insert(state.cleanups, context.subscribeScene(request))
			end
			if type(target) == "table" and type(rawget(target, "_observers")) == "table" then
				local hooks = rawget(target, "_observers") :: any
				hooks[request] = true
				table.insert(state.cleanups, function()
					hooks[request] = nil
				end)
			end
			request()
		end
		observer.observe, observer.unobserve, observer.disconnect = observe, unobserve, disconnect
		return observer
	end
	local function mutation(callback: (any, any) -> ()): Record
		local observer: Record = {}
		local observed: { [any]: () -> () } = {}
		local records: { any } = {}
		local scheduled: thread? = nil
		local function takeRecords(): any
			local result = records
			records = {}
			return Arrays.adopt(result, #result)
		end
		local function disconnect()
			for target, cleanup in table.clone(observed) do
				observed[target] = nil
				cleanup()
			end
			if scheduled then
				task.cancel(scheduled)
				scheduled = nil
			end
			table.clear(records)
		end
		local function release()
			disconnect()
			releases[release] = nil
		end
		releases[release] = true
		local function observe(a: any, b: any?, c: any?)
			assert(not destroyed, "Observer owner is destroyed")
			local target = if a == observer then b else a
			local options: Record = (if a == observer then c else b) or {}
			assert(type(target) == "table", "Mutation target must be a native DOM proxy")
			assert(
				options.attributes
					or options.childList
					or options.characterData
					or options.attributeFilter
					or options.attributeOldValue
					or options.characterDataOldValue,
				"Mutation options must observe a change type"
			)
			if observed[target] then
				observed[target]()
			end
			local hooks = rawget(target, "_mutationObservers") :: any
			assert(type(hooks) == "table", "Mutation target must belong to the native browser boundary")
			local function receive(record: Record)
				if record.target ~= target and not options.subtree then
					return
				end
				if record.type == "attributes" then
					if not (options.attributes or options.attributeFilter or options.attributeOldValue) then
						return
					end
					if options.attributeFilter and not table.find(options.attributeFilter, record.attributeName) then
						return
					end
				elseif record.type == "childList" and not options.childList then
					return
				elseif
					record.type == "characterData" and not (options.characterData or options.characterDataOldValue)
				then
					return
				end
				local entry = table.clone(record)
				if record.type == "attributes" and not options.attributeOldValue then
					entry.oldValue = Nulls.value
				end
				if record.type == "characterData" and not options.characterDataOldValue then
					entry.oldValue = Nulls.value
				end
				table.insert(records, entry)
				if not scheduled then
					scheduled = task.defer(function()
						scheduled = nil
						if #records > 0 then
							callback(takeRecords(), observer)
						end
					end)
				end
			end
			hooks[receive] = true
			observed[target] = function()
				hooks[receive] = nil
			end
		end
		observer.observe, observer.disconnect, observer.takeRecords = observe, disconnect, takeRecords
		return observer
	end
	local function constructor(factory: (any) -> Record): any
		return setmetatable({ new = factory }, {
			__call = function(_self, callback: any)
				return factory(callback)
			end,
		})
	end
	return {
		ResizeObserver = constructor(resize),
		MutationObserver = constructor(mutation),
		destroy = function()
			destroyed = true
			for release in table.clone(releases) do
				release()
			end
		end,
	}
end
return SourceObservers
