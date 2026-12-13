--!optimize 2
-- Studio client. Use real JS constructor and operation dispatch.
local demo = game.ReplicatedStorage.RobloxStylingDemo
local runtime = demo.CssReact
local react = require(demo.Packages.React)
local source = require(runtime.SourceRuntime).create(react)
local ops = require(runtime.SourceOperations)
local dom = require(runtime.DomElements)
local arrays = require(runtime.Arrays)
local ctor = source.globals.ResizeObserver
local root = Instance.new("Frame")
local listeners = {}
local function target(width)
	local frame = Instance.new("Frame")
	frame.Parent = root
	local bounds =
		{ width = width, height = 30, contentWidth = width - 10, contentHeight = 24, contentX = 5, contentY = 3 }
	local boundary = dom.create(frame, {
		getLayoutBox = function()
			return bounds
		end,
		getResolvedProperty = function()
			return "1px"
		end,
		subscribeScene = function(listener)
			listeners[listener] = true
			return function()
				listeners[listener] = nil
			end
		end,
	}, {})
	return boundary, bounds
end
local a, x = target(100)
local b, y = target(200)
local function flush()
	for listener in listeners do
		listener(1)
	end
	task.wait()
end
local batches = {}
local observer
local callback = ops.functionSlots(function(self, _, entries, instance)
	assert(instance == observer and self == observer)
	table.insert(batches, entries)
end, "", 2, "ordinary")
local ok, reason = pcall(function()
	assert(ops.unary("typeof", ctor) == "function")
	observer = ops.construct(ctor, arrays.adopt({ callback }, 1))
	assert(not pcall(ops.callField, observer, "observe", 1, ops.object()))
	local options = ops.object()
	ops.define(options, "box", "border-box")
	ops.callField(observer, "observe", 1, a.element)
	ops.callField(observer, "observe", 2, b.element, options)
	ops.set(options, "box", "invalid")
	assert(not pcall(ops.callField, observer, "observe", 2, b.element, options))
	flush()
	assert(#batches == 1 and arrays.length(batches[1]) == 2)
	local entry = ops.get(batches[1], 0)
	assert(ops.get(entry, "target") == a.element and ops.get(batches[1], 1).target == b.element)
	local rect = ops.get(entry, "contentRect")
	assert(ops.get(rect, "width") == 90 and rect.left == 4 and rect.top == 2 and rect.bottom == 26)
	assert(ops.get(ops.get(ops.get(entry, "borderBoxSize"), 0), "inlineSize") == 100)
	x.contentWidth = 75
	y.contentWidth = 170
	flush()
	assert(#batches == 2 and arrays.length(batches[2]) == 1 and batches[2][1].contentRect.width == 75)
	y.width = 220
	flush()
	assert(#batches == 3 and batches[3][1].target == b.element)
	ops.callField(observer, "unobserve", 1, a.element)
	x.width = 120
	x.contentWidth = 105
	flush()
	assert(#batches == 3)
	ops.callField(observer, "disconnect", 0)
	assert(next(listeners) == nil)
	ops.callField(observer, "observe", 1, b.element)
	source.destroy()
	task.wait()
	assert(#batches == 3 and next(listeners) == nil)
end)
source.destroy()
a.release()
b.release()
root:Destroy()
if not ok then
	error(reason)
end
return { batches = #batches }
