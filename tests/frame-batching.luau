--!optimize 2
-- Run in a gallery client with the actual isolated reconciler.
local runtime = game.ReplicatedStorage.RobloxStylingDemo
local packages = runtime.Packages
local react = require(packages.React)
local renderer = require(runtime.CssReact).createRenderer(packages.node_modules["@jsdotlua"]["react-reconciler"])
local source = require(runtime.CssReact.SourceRuntime).create(react, {
	flushSync = renderer.flushSync,
	batchedUpdates = renderer.batchedUpdates,
})
local globals = source.globals
local gui = Instance.new("ScreenGui")
gui.Parent = game.Players.LocalPlayer.PlayerGui
local mount = Instance.new("Frame")
mount.Parent = gui
local root = renderer.createRoot(mount, {version=1, nodes={}, properties={}}, {})
local commits, events = {}, {}
local set
local function component()
	local value, update = react.useState(0)
	set = update
	react.useLayoutEffect(function()
		table.insert(commits, value)
	end)
	return nil
end
local ok, reason = pcall(function()
	root.render(react.createElement(component))
	local cancelled = globals.requestAnimationFrame(function() table.insert(events, "cancelled") end)
	globals.cancelAnimationFrame(cancelled)
	local resume = Instance.new("BindableEvent")
	local first, later
	globals.requestAnimationFrame(function(timestamp)
		first = timestamp
		set(1)
		set(function(n) return n + 1 end)
		table.insert(events,"first")
		globals.requestAnimationFrame(function(nextTime)
			later = nextTime
			set(6)
			table.insert(events,"nested")
		end)
		resume.Event:Wait()
		set(7)
		table.insert(events,"resumed")
	end)
	globals.requestAnimationFrame(function(timestamp)
		table.insert(events, if timestamp == first then "second" else "wrong-time")
		set(3)
		renderer.flushSync(function() set(4) end)
		table.insert(events, if commits[#commits] == 4 then "flushed" else "stale")
		set(5)
	end)
	for _=1,4 do game:GetService("RunService").PreRender:Wait() end
	resume:Fire()
	task.wait()
	resume:Destroy()
	assert(first and later and later>first)
	assert(table.concat(events,",")=="first,second,flushed,nested,resumed", table.concat(events,","))
	assert(table.concat(commits,",")=="0,2,4,5,6,7", table.concat(commits,","))
end)
source.destroy()
renderer.destroy()
gui:Destroy()
assert(ok,reason)
return {commits=table.concat(commits,","),events=table.concat(events,",")}
