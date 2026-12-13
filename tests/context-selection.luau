--!optimize 2
-- Run in a Studio client with the gallery's real React peer.
local demo = game.ReplicatedStorage.RobloxStylingDemo
local React = require(demo.Packages.React)
local ReactRoblox = require(demo.Packages.ReactRoblox)
local ops = require(demo.CssReact.SourceOperations)
local bridge = require(demo.CssReact.SourceReact).create(React, React.createElement, function(x) return x end)
local source = bridge.react
ops.registerNative(source.useContext, "free", "useContext", 1)
local context = source.createContext(nil)
local reader = ops.functionSlots(function(_, _, token)
	return ops.contextValue(source, source.useContext, context, token)
end, "reader", 0, "ordinary")
ops.linkContext(reader, context)
local selected = ops.contextSelection(reader, {"a"})
local make = ops.literalShape({"a", "b"})
local calls, full, observed = 0, 0, nil
local function Consumer()
	calls += 1
	observed = ops.get(selected(reader), "a")
	return nil
end
local function Whole()
	full += 1
	reader()
	return nil
end
local folder = Instance.new("Folder")
local root = ReactRoblox.createLegacyRoot(folder)
local children = {Consumer=React.createElement(Consumer), Whole=React.createElement(Whole)}
local function render(value)
	root:render(bridge.nativeElement(context, {value=value, children=children}))
end
local ok, reason = pcall(function()
	local value = make({a=1,b=1})
	render(value)
	assert(calls==1 and observed==1 and full==1)
	render(make({a=1,b=2}))
	assert(calls==1 and full==2, "unrelated change woke reader "..calls.."/"..full)
	render(make({a=false,b=2}))
	assert(calls==2 and observed==false)
	render(make({b=2}))
	assert(calls==3 and observed==nil)
	render(make({a=0/0}))
	render(make({a=0/0}))
	assert(calls==4 and observed~=observed)
	render(make({a=0}))
	render(make({a=-1/math.huge}))
	assert(calls==6 and 1/observed==-math.huge)
	local getterCalls=0
	local function dynamic()
		local out=ops.object()
		local get=ops.functionSlots(function() getterCalls+=1 return 3 end,"",0,"arrow")
		ops.defineAccessor(out,"a",get,nil,true,true)
		return out
	end
	render(dynamic())
	render(dynamic())
	assert(calls==8 and getterCalls==2 and observed==3)
	local release=ops.registerCall(reader,function(_,_,args)
		assert(require(demo.CssReact.Arrays).length(args)==0)
		return 42
	end)
	assert(selected(reader)==42)
	release()
	assert(selected(ops.functionSlots(function() return 11 end,"",0,"arrow"))==11)
end)
root:unmount()
folder:Destroy()
bridge.destroy()
if not ok then error(reason) end
return {selected=calls,full=full}
