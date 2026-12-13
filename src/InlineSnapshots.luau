--!optimize 2
--!strict
local Css = require(script.Parent.Runtime)
local StyleObjects = require(script.Parent.StyleObjects)
local Objects = require(script.Parent.SourceObjects)
local InlineSnapshots = {}

-- Only the intrinsic parser supplies entries here. Neither an arbitrary
-- frozen style nor a caller-owned inline packet proves token ownership.
local validated: { [Css.Declaration]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local owned: { [Css.InlineStyle]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function freeze(value: any)
	if type(value) ~= "table" then return end
	for _, child in value do freeze(child) end
	table.freeze(value)
end

type Parse = (string, any) -> ()
type Slot = { value: any, entry: StyleObjects.Entry }
type Append = (string, any, {StyleObjects.Entry}, Parse) -> Slot?
export type Cache = {
	append: Append,
	project: ({string}, any, {StyleObjects.Entry}, Parse) -> (),
}

-- Each HTML factory owns a bounded set of scalar declaration inputs.
-- Always enumerate current keys and read current values in source order.
function InlineSnapshots.create(): Cache
	local recent: { [string]: {Slot} } = {}
	local names = 0
	local function append(name: string, value: any, entries: {StyleObjects.Entry}, parse: Parse): Slot?
		if #name > 128 or not (type(value) == "number" or type(value) == "string" and #value <= 512) then
			parse(name, value)
			return nil
		end
		local slots = recent[name]
		if slots then
			for _, slot in slots do
				if Objects.is(slot.value, value) then
					table.insert(entries, slot.entry)
					return slot
				end
			end
		end
		local before = #entries
		parse(name, value)
		if #entries == before then return nil end
		local entry = entries[#entries]
		if not entry.declaration then return nil end
		local checked = assert(Css.InlineStyle.copy({declarations = {entry.declaration}}))
		local saved = { name = entry.name, declaration = checked.declarations[1] }
		freeze(saved)
		validated[checked.declarations[1]] = true
		entries[#entries] = saved
		if not slots then
			if names == 128 then table.clear(recent) names = 0 end
			names += 1
			slots = {}
			recent[name] = slots
		end
		if #slots == 4 then table.remove(slots, 1) end
		local slot = {value = value, entry = saved}
		table.insert(slots, slot)
		return slot
	end
	-- Compiler shapes keep their ordered key vector until a structural
	-- write detaches it. Bind each index to its last validated declaration,
	-- never the mutable source record or a caller-visible entries array.
	local plans: { [{string}]: {[number]: Slot} } = setmetatable({}, {__mode="k"}) :: any
	local count = 0
	local function project(keys: {string}, source: any, entries: {StyleObjects.Entry}, parse: Parse)
		local plan = plans[keys]
		if not plan and table.isfrozen(keys) and #keys <= 32 then
			if count == 32 then table.clear(plans) count = 0 end
			count += 1
			plan = {}
			plans[keys] = plan
		end
		for index, name in keys do
			local value = rawget(source, name)
			local previous = plan and plan[index]
			if previous and Objects.is(previous.value, value) then
				table.insert(entries, previous.entry)
			else
				local slot = append(name, value, entries, parse)
				if plan then plan[index] = slot end
			end
		end
	end
	return {append=append, project=project}
end

function InlineSnapshots.copy(style: Css.InlineStyle): Css.InlineStyle
	if owned[style] then return style end
	return assert(Css.InlineStyle.copy(style))
end

function InlineSnapshots.fromStyle(style: StyleObjects.Style): Css.InlineStyle
	local inline = StyleObjects.toInline(style)
	if inline.properties then
		return assert(Css.InlineStyle.copy(inline))
	end
	for _, declaration in inline.declarations do
		if not validated[declaration] then return assert(Css.InlineStyle.copy(inline)) end
	end
	table.freeze(inline.declarations)
	table.freeze(inline)
	owned[inline] = true
	return inline
end
return InlineSnapshots
