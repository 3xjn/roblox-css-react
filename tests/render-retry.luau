--!optimize 2
-- Render-phase updates retry a component before its layout effects commit.
local demo = game.ReplicatedStorage.RobloxStylingDemo
local React = require(demo.Packages.React)
local ReactRoblox = require(demo.Packages.ReactRoblox)
local ops = require(demo.CssReact.SourceOperations)
local bridge = require(demo.CssReact.SourceReact).create(React, React.createElement, function(x) return x end)
local folder = Instance.new("Folder")
local root = ReactRoblox.createLegacyRoot(folder)
local source = bridge.react
local attempts, calls, effects = {}, 0, 0
local function body(_, _, props)
	local value, set = React.useState(0)
	local n = props.n
	if value ~= n then set(n) end
	local function memo()
		calls += 1
		return {}
	end
	local result = ops.callWithClosure(source.useMemo, nil, memo, {n,nil,false}, 3, 0)
	local callback = ops.callWithClosure(source.useCallback, nil, function() return n end, {n}, 1, 0)
	local moving = ops.callWithClosure(source.useMemo, nil, function() return value end, {value}, 1, 0)
	ops.callWithClosure(source.useLayoutEffect, nil, function() effects += 1 end, {n}, 1, 0)
	table.insert(attempts,{result=result,callback=callback,moving=moving})
	return nil
end
local fixture = ops.functionSlots(body, "Retry", 1, "ordinary")
local ok, reason = pcall(function()
	for n=1,3 do
		root:render(bridge.nativeElement(fixture, {n=n}))
		local a,b = attempts[2*n-1], attempts[2*n]
		assert(#attempts == 2*n and a and b, "missing retry")
		assert(a.moving == n-1 and b.moving == n, "stale retry value")
		assert(a.result == b.result and a.callback == b.callback, "lost retry identity at "..n.." calls="..calls)
		assert(b.callback()==n and effects==n and calls==n, "memo or effect lifetime")
		if n>1 then assert(attempts[2*n-2].callback ~= b.callback, "old callback retained") end
	end
end)
root:unmount()
bridge.destroy()
folder:Destroy()
assert(ok,reason)
return {attempts=#attempts,calls=calls,effects=effects}
