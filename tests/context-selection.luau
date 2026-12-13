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
local second = ops.contextSelection(reader, {"b"})
local make = ops.literalShape({"a", "b"})
local calls, full, observed = 0, 0, nil
local sibling, late, lateCalls = 0, nil, 0
local function Sibling()
	sibling += 1
	second(reader)
	return nil
end
local function Late()
	lateCalls += 1
	late(reader)
	return nil
end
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
local children = {Consumer=React.createElement(Consumer), Whole=React.createElement(Whole),
	Sibling=React.createElement(Sibling), Late=React.createElement(Late)}
local function provider(value)
	return bridge.nativeElement(context, {value=value, children=children})
end
local function render(value)
	root:render(provider(value))
end
local ok, reason = pcall(function()
	local value = make({a=1,b=1})
	local initial = provider(value)
	late = ops.contextSelection(reader, {"a"})
	root:render(initial)
	assert(calls==1 and observed==1 and full==1)
	render(make({a=1,b=2}))
	assert(calls==1 and full==2, "unrelated change woke reader "..calls.."/"..full)
	assert(lateCalls==2 and sibling==2,"late or sibling reader missed a context update")
	render(make({a=false,b=2}))
	assert(calls==2 and observed==false)
	assert(sibling==2 and lateCalls==3,"independent groups shared a subscription")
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
	-- Narrow readers must retain their subscription in either link order.
	-- Stress the field and provider caps separately, including tied sizes.
	local function mixed(broadFirst, many)
		local wide=source.createContext(nil)
		local readWide=ops.functionSlots(function(_,_,token)
			return ops.contextValue(source,source.useContext,wide,token)
		end,"readWide",0,"ordinary")
		ops.linkContext(readWide,wide)
		local keys={"b"}
		if not many then
			for i=2,32 do keys[i]="key"..i end
		end
		local narrow,broad
		if broadFirst then broad=ops.contextSelection(readWide,keys) end
		if many then
			for i=1,7 do ops.contextSelection(readWide,{"a"..i}) end
		end
		narrow=ops.contextSelection(readWide,{"a"})
		if not broadFirst then broad=ops.contextSelection(readWide,keys) end
		local aCount,bCount=0,0
		local elements={
			Narrow=React.createElement(function()
				aCount+=1
				assert(narrow(readWide).a==aCount)
				return nil
			end),
			Broad=React.createElement(function()
				bCount+=1
				assert(broad(readWide).b==math.min(bCount,2))
				return nil
			end),
		}
		for _,record in {make({a=1,b=1}),make({a=1,b=2}),make({a=2,b=2})} do
			root:render(bridge.nativeElement(wide,{value=record,children=elements}))
		end
		assert(aCount==2 and bCount==3,"inconsistent mixed subscription plan")
	end
	for _,first in {true,false} do
		mixed(first,true)
		mixed(first,false)
	end
end)
root:unmount()
folder:Destroy()
bridge.destroy()
if not ok then error(reason) end
return {selected=calls,full=full,sibling=sibling,late=lateCalls}
