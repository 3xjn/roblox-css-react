--!optimize 2
-- Run in the gallery client using stud run --vm client.
local runtime = game.ReplicatedStorage.RobloxStylingDemo.CssReact
local ops = require(runtime.SourceOperations)
local records = require(runtime.Records)
local arrays = require(runtime.Arrays)
assert(ops.scalarInputs(true, false, 0, nil, 0/0, -math.huge))
assert(not ops.scalarInputs(0, nil, {}) and not ops.scalarInputs("1"))
assert(not ops.scalarInputs(require(runtime.Nulls).value))
local props = ops.object()
do
	local token = {}
	local a = arrays.adopt({[1]=false,[3]=token,[4]=0},5,{0,2,3,4})
	local b = arrays.adopt({false,true,token,-0.0},5)
	local some,every = ops.get(a,"some"),ops.get(a,"every")
	local calls = 0
	local function different(_,_,item,index)
		calls += 1
		return not ops.strictEqual(item,ops.get(b,index))
	end
	local function same(_,_,item,index)
		return not different(nil,nil,item,index)
	end
	assert(not ops.callIndexedTest(some,a,different,b,false))
	assert(ops.callIndexedTest(every,a,same,b,true) and calls==0)
	arrays.set(b,2,{})
	assert(ops.callIndexedTest(some,a,different,b,false) and not ops.callIndexedTest(every,a,same,b,true))
	arrays.set(b,2,token)
	arrays.set(a,3,0/0); arrays.set(b,3,0/0)
	assert(ops.callIndexedTest(some,a,different,b,false) and calls==0)
	arrays.set(a,3,1); arrays.set(b,3,1)
	arrays.remove(b,4)
	assert(not ops.callIndexedTest(some,a,different,b,false) and calls==4)
	local saved
	local release=ops.registerCall(some,function(_,receiver,args)
		assert(receiver==a and arrays.length(args)==1)
		saved=args[1]
		return "redirect"
	end)
	assert(ops.callIndexedTest(some,a,different,b,false)=="redirect")
	release()
	assert(ops.get(saved,"length")==2 and not ops.callSlots(saved,nil,2,false,0))
	b=arrays.adopt({true},1)
	assert(ops.callSlots(saved,nil,2,false,0),"escaped predicate lost live capture")
	local getter=ops.object()
	local reads=0
	ops.defineAccessor(getter,"0",ops.functionSlots(function() reads+=1;return true end,"",0,"method"),nil,true,true)
	b=getter
	assert(ops.callIndexedTest(some,a,different,b,false) and reads==1)
end
do
	local React = require(runtime.SourceReact)
	local bridge = React.create({},function(tag,config) return {type=tag,props=config} end,function(e) return e end)
	local source = bridge.react
	local symbol = require(runtime.SourceSymbols).Symbol("private")
	local function snapshot(input)
		local element = source.createElement("div", input)
		return React.info(element).props, element.props
	end
	local input = records.adopt({id="one",hidden=false},{"id","missing","hidden"})
	rawset(input,"unowned","ignore")
	local view,native = snapshot(input)
	assert(view~=input and native~=view and native.hidden==false and not native.unowned and not view.unowned)
	ops.remove(input,"id")
	ops.define(view,"extra",true)
	native.hidden=true
	assert(view.id=="one" and view.hidden==false and not records.hasOwn(input,"extra"))
	assert(table.concat(records.ownKeys(view),",")=="id,missing,hidden,extra")
	ops.define(input,"key",123)
	ops.define(input,"ref",require(runtime.Nulls).value)
	ops.define(input,symbol,"omit")
	ops.define(input,"__source","dev")
	ops.define(input,"__self","dev")
	ops.define(input,"tail","end")
	view,native=snapshot(input)
	assert(table.concat(records.ownKeys(view),",")=="missing,hidden,ref,tail")
	assert(native.key=="123" and native.ref==nil and native.tail=="end" and native[symbol]==nil)
	assert(not native.__source and not native.__self and not records.hasOwn(view,symbol))
	local reads=0
	ops.defineAccessor(input,"getter",ops.functionSlots(function() reads+=1 return reads end,"",0,"method"),nil,true,true)
	view,native=snapshot(input)
	assert(view.getter==1 and native.getter==1 and reads==1)
	local override=source.createElement("div",records.adopt({children="before"},{"children"}),"after")
	assert(override.props.children=="after" and React.info(override).props.children=="after")
	bridge.destroy()
end
do
	local make = ops.literalShape({"pending", "value"})
	local record, sibling = make({pending=false}), make({})
	assert(ops.forwardField(record,"value","pending") == false and record.value == false)
	ops.set(record,"pending",nil)
	assert(ops.forwardField(record,"added","pending") == nil)
	assert(records.hasOwn(record,"added") and not records.hasOwn(sibling,"added"))
	local order = {}
	ops.defineAccessor(record,"pending",ops.functionSlots(function(self)
		assert(self == record)
		table.insert(order,"read")
		return 42
	end,"",0,"method"),nil,true,true)
	ops.defineAccessor(record,"value",nil,ops.functionSlots(function(self,_,value)
		assert(self == record and value == 42)
		table.insert(order,"write")
	end,"",1,"method"),true,true)
	assert(ops.forwardField(record,"value","pending") == 42 and table.concat(order,",") == "read,write")
	local parent = make({pending=7})
	local child = ops.object(parent)
	assert(ops.forwardField(child,"value","pending") == 7 and child.value == 7)
	local frozen = table.freeze(make({pending=6,value=4}))
	assert(not pcall(ops.forwardField,frozen,"value","pending") and frozen.value == 4)
end
do
	local dom = require(runtime.DomElements)
	local root = Instance.new("Frame")
	local opts = {document={}, documentRoot=root}
	local parent = {}
	local first,second = {parent=parent},{parent=parent}
	parent.children = {first,second}
	local nested = {parent=first}
	first.children = {nested}
	local function attach(node)
		local frame = Instance.new("Frame")
		frame.Parent = root
		return dom.create(frame,{getNode=function() return node end},opts)
	end
	local b,a,c = attach(second),attach(first),attach(nested)
	assert(a.element.compareDocumentPosition(b.element)==4 and b.element.compareDocumentPosition(a.element)==2)
	assert(c.element.compareDocumentPosition(b.element)==4 and a.element.compareDocumentPosition(c.element)==20)
	parent.children = {second,first}
	assert(c.element.compareDocumentPosition(b.element)==2 and b.element.compareDocumentPosition(c.element)==4)
	a.release();b.release();c.release()
	root:Destroy()
end
do
	local dom = require(runtime.DomElements)
	local events = require(runtime.SourceEvents).create(ops)
	local frame = Instance.new("Frame")
	local boundary = dom.create(frame, {}, {events=events})
	local element = boundary.element
	local off = dom.bindEvent(element,"input",function() end)
	assert(events.listenerCount()==1)
	off()
	off()
	assert(events.listenerCount()==0)
	local later = dom.bindClick(element,function() end)
	local listener = function() end
	assert(select("#",events.addEventListener(element,"change",listener,false))==0)
	assert(events.listenerCount()==2)
	boundary.release()
	assert(events.listenerCount()==0)
	assert(not pcall(events.removeEventListener,element,"change",listener,false))
	events.destroy()
	later()
	later()
	frame:Destroy()
end
do
	local function run(...) return select("#", ...), "ignored" end
	local namespace = table.freeze(records.adopt({run=run}, {"run"}))
	local release = ops.registerNamespace(namespace, "test")
	assert(ops.callField(namespace, "run", 2, false, nil) == 2)
	assert(select("#", ops.callField(namespace, "run", 0)) == 1)
	local clear = ops.registerCall(run, function() return 45 end)
	assert(ops.callField(namespace, "run", 0) == 45)
	clear()
	release()
	local host = records.adopt({n=17}, {"n"})
	local method = ops.registerNative(function(self) return self.n end, "method")
	ops.define(host, "read", method)
	assert(ops.callField(host, "read", 0) == 17)
	assert(not pcall(ops.callField, nil, "read", 0))
end
do
	local namespace = table.freeze(records.adopt({flag=false, count=3}, {"flag","count","toString"}))
	local release = ops.registerNamespace(namespace, "test")
	local releaseAgain = ops.registerNamespace(namespace, "test")
	assert(ops.get(namespace, "flag") == false and ops.get(namespace, "count") == 3)
	assert(ops.get(namespace, "toString") == nil and type(ops.get(namespace, "hasOwnProperty")) == "function")
	release()
	assert(ops.get(namespace, "count") == 3)
	releaseAgain()
	local clear = ops.registerObject(namespace, {
		hasOwn=function() return true end,
		get=function() return "replacement" end,
		ownKeys=function() return {} end,
		enumerable=function() return true end,
	})
	assert(ops.get(namespace,"count") == "replacement")
	clear()
	local untracked = records.adopt({visible=1}, {"visible"})
	rawset(untracked, "hidden", 42)
	local close = ops.registerNamespace(table.freeze(untracked), "untracked")
	assert(ops.get(untracked, "visible") == 1 and ops.get(untracked, "hidden") == nil)
	close()
	assert(ops.get(untracked, "hidden") == nil)
	local visible, hidden = ops.readPattern({"visible", "hidden"}, false)(untracked)
	assert(visible == 1 and hidden == nil)
	local live = records.adopt({slot = 2}, {"slot"})
	local releaseLive = ops.registerObject(live, {
		liveField = "slot",
		hasOwn = function(_, key) return key == "slot" end,
		get = function(owner, key) return owner[key] end,
		ownKeys = function() return {"slot"} end,
		enumerable = function() return true end,
	})
	assert(ops.get(live, "slot") == 2)
	live.slot = false
	assert(ops.get(live, "slot") == false)
	releaseLive()
	records.setPrototype(live, records.adopt({extra = 3}, {"extra"}))
	assert(ops.get(live, "extra") == 3)
	local host = {}
	local releaseHost = ops.registerObject(host, setmetatable({
		hasOwn=function() return false end,
		prototype=function() return nil end,
	}, {__index=function(_, key) error("Unowned field probed " .. key) end}))
	assert(ops.get(host, "absent") == nil)
	releaseHost()
end
do
	local functions=require(runtime.FunctionValues)
	local states=require(runtime.SourceFunctionStates)
	local function body(receiver,target,...)
		assert(target==nil and select("#",...)==3 and select(2,...)==false and select(3,...)==nil)
		return receiver
	end
	local method=ops.functionSlots(body,"f",3,"method")
	local other=ops.functionSlots(body,"f",3,"method")
	local arrow=ops.functionSlots(body,"f",3,"arrow")
	assert(method~=other and method(42,nil,false,nil)==42)
	ops.set(method,"tag",1)
	assert(ops.get(other,"tag")==nil and ops.get(method,"length")==3)
	local state=assert(states[method])
	assert(functions.invokeSlots(method,42,nil,false,nil)==42)
	assert(functions.invokeSlots(arrow,42,nil,false,nil)==nil)
	local args={nil,false}
	assert(functions.invokePacket(method,42,"dynamic",args,3,true,true)==42)
	assert(not arrays.owns(args) and rawget(state,"dispatch")==nil)
	assert(not pcall(functions.invokePacket,method,42,"dynamic",args,3,true))
	local packet=arrays.adopt(args,3)
	assert(functions.invokePacket(method,42,"dynamic",packet,nil,true)==42)
	assert(rawget(state,"dispatch")==nil)
	assert(ops.call(method,42,packet)==42)
	assert(ops.call(method,19,packet)==19)
	assert(functions.invokePacket(method,42,"dynamic",packet,1,true)==42)
	assert(ops.callPositional(method,19,{nil,false},3)==19)
	assert(rawget(state,"dispatch")==nil and rawget(states[other],"dispatch")==nil)
	assert(ops.call(arrow,42,packet)==nil)
end
do
	local symbol=require(runtime.SourceSymbols).Symbol
	assert(ops.string(-0.0)=="0" and ops.string(9007199254740991)=="9007199254740991")
	assert(ops.string(-9007199254740991)=="-9007199254740991" and ops.string(1e21)=="1e+21")
	assert(ops.string(0.000001)=="0.000001" and ops.string(1e-7)=="1e-7")
	assert(ops.string(nil)=="undefined" and ops.string(require(runtime.Nulls).value)=="null")
	assert(not pcall(ops.string,symbol("bad")))
	local calls, conversions=0,0
	local input=records.adopt({value=50},{"value"})
	local render=ops.recordBuilder(ops,function(o,_,_,a)
		calls+=1
		local out=o.object()
		o.set(out,"width",o.string(o.get(a,"value")).."%")
		return out
	end)
	local function run() return render(nil,nil,input,nil).width end
	assert(run()=="50%" and run()=="50%" and calls==1)
	ops.set(input,"value",5.25)
	assert(run()=="5.25%" and calls==2)
	local object=ops.object()
	ops.define(object,symbol.toPrimitive,ops.functionSlots(function(receiver,_,hint)
		assert(receiver==object)
		if hint=="default" then return "add" end
		assert(hint=="string")
		conversions+=1
		return conversions
	end,"convert",1,"method"))
	assert(ops.binary("+","",object)=="add")
	ops.set(input,"value",object)
	assert(run()=="1%" and run()=="2%" and calls==4)
end
do
	local bridgeModule = require(runtime.SourceReact)
	local render
	local bridge = bridgeModule.create({
		forwardRef=function(callback) render=callback return {} end,
	},function(tag, props) return {type=tag, props=props} end,function(element) return element end)
	local tag = bridge.react.forwardRef(function(props, ref)
		assert(ref == 42 and not records.hasOwn(props, "ref"))
		return props
	end)
	local input = records.adopt({ref=1, label="keep"}, {"ref","label","missing"})
	assert(ops.binary("in","missing",input) and ops.binary("in","toString",input))
	assert(not ops.binary("in","extra",input))
	local inherited=ops.object(input)
	assert(ops.binary("in","missing",inherited))
	assert(not ops.binary("in","toString",ops.object(require(runtime.Nulls).value)))
	local symbol = require(runtime.SourceSymbols).Symbol("omit")
	ops.define(input,symbol,true)
	local props = render(input,42)
	assert(props.label=="keep" and records.hasOwn(props,"missing") and not records.hasOwn(props,symbol))
	assert(input.ref==1 and ops.get(input,symbol))
	local reads = 0
	ops.defineAccessor(input,"live",ops.functionSlots(function() reads+=1 return 7 end,"",0,"method"),nil,true,true)
	assert(render(input,42).live==7 and reads==1)
	local legacy=ops.functionValue(function(owner,args)
		assert(owner==nil and arrays.length(args)==2 and arrays.has(args,1))
		assert(args[1]==input and args[2]==nil)
		return "rendered"
	end,"Inspect",1,"ordinary")
	local wrapper=bridge.nativeElement(legacy,{}).type
	assert(wrapper(input,"legacy")=="rendered")
	local slot=ops.functionSlots(function(owner,target,...)
		assert(owner==nil and target==nil and select("#",...)==2)
		local props,ref=...
		assert(props==input and ref==nil)
		return "slot","ignored"
	end,"Slot",1,"ordinary")
	local direct=bridge.nativeElement(slot,{}).type
	assert(direct(input,"legacy")=="slot")
	local a = bridgeModule.info(bridge.react.createElement(tag, nil)).projection
	local b = bridgeModule.info(bridge.react.createElement(tag, nil)).projection
	assert(a~=b and a.type==tag and b.type==tag and a.props~=b.props)
	ops.remove(a,"ref")
	assert(records.hasOwn(b,"ref") and table.concat(records.ownKeys(b),",")=="$$typeof,type,key,ref,props")
	bridge.destroy()
	assert(wrapper(input)==nil and direct(input)==nil)
end
do
	local calls, cleanups = 0, 0
	local bridge = require(runtime.SourceReact).create({
		useRef=function() return {} end,
		useLayoutEffect=function() end,
		useMemo=function(callback) return callback(7,nil) end,
		useEffect=function(callback) return callback end,
		useCallback=function(callback) return callback end,
	},nil,nil)
	local function body(receiver,target,x,y)
		assert(receiver==nil and target==nil and x==7 and y==nil)
		calls+=1
		return false
	end
	local hooks = bridge.react
	local vector = {1,nil,false}
	assert(ops.callWithClosure(hooks.useMemo,hooks,body,vector,3,2)==false and calls==1)
	assert(not arrays.owns(vector))
	local function effect()
		calls+=1
		return ops.functionSlots(function() cleanups+=1 end,"",0,"arrow")
	end
	local first = ops.callWithClosure(hooks.useEffect,hooks,effect,{},0,0)
	local second = ops.callWithClosure(hooks.useEffect,hooks,effect,{},0,0)
	assert(first~=second and calls==1)
	first()()
	assert(calls==2 and cleanups==1)
	local a = ops.callWithClosure(hooks.useCallback,hooks,body,{},0,2)
	local b = ops.callWithClosure(hooks.useCallback,hooks,body,{},0,2)
	assert(a~=b and ops.get(a,"length")==2 and ops.get(a,"name")=="" and ops.get(a,"prototype")==nil)
	assert(ops.callSlots(a,hooks,2,7,nil)==false and calls==3)
	local function observe(owner,callback,list)
		assert(owner==hooks and arrays.owns(list) and arrays.length(list)==2 and arrays.has(list,1))
		assert(ops.get(callback,"length")==0 and require(runtime.SourceFunctionStates)[callback].nullReturn=="always")
		return callback
	end
	local custom = ops.functionSlots(function(owner,_,callback,list) return observe(owner,callback,list) end,"",2,"method")
	local function nothing() return require(runtime.Nulls).value end
	local escaped = ops.callWithClosure(custom,hooks,nothing,{1},2,0,"always")
	local release = ops.registerCall(hooks.useMemo,function(_,owner,args) return observe(owner,args[1],args[2]) end)
	assert(ops.callWithClosure(hooks.useMemo,hooks,nothing,{1},2,0,"always")~=escaped)
	release()
	bridge.destroy()
	assert(second()==nil and calls==3 and not pcall(ops.callWithClosure,hooks.useMemo,hooks,body,{},0,2))
end
do
	-- Model selection by native dependency identity, including a retry that
	-- selects a previously discarded render. Only selected bodies may escape.
	local ref, previous, selected, retry = {}, nil, nil, nil
	local bridge = require(runtime.SourceReact).create({
		useRef=function() return ref end,
		useLayoutEffect=function(commit) commit() end,
		useCallback=function(candidate,deps)
			if previous~=deps then previous,selected=deps,candidate else retry=candidate end
			return selected
		end,
	},nil,nil)
	local function render(key,value)
		return ops.callWithClosure(bridge.react.useCallback,nil,function(_,_,n)
			return value+n
		end,{key,nil},2,1)
	end
	local first=render(1,10)
	assert(render(1,20)==first and first(3)==13)
	local discarded=retry
	selected=discarded
	local replay=render(1,30)
	assert(replay~=first and replay(3)==23 and discarded(4)==24)
	local changed=render(2,40)
	assert(changed~=replay and changed(3)==43 and ops.get(changed,"length")==1)
	local constant=ops.callWithClosure(bridge.react.useCallback,nil,function()
		return require(runtime.Nulls).value
	end,{3},1,0,"always")
	assert(require(runtime.SourceFunctionStates)[constant].nullReturn=="always")
	bridge.destroy()
	assert(discarded(4)==nil and selected()==nil)
end
do
	local wrapped, calls, cleaned = nil, 0, {}
	local bridge = require(runtime.SourceReact).create({
		useRef=function() return {} end,
		useLayoutEffect=function() end,
		useEffect=function(fn) return fn end,
		useCallback=function(fn) return fn end,
	},nil,nil)
	local function effect()
		calls+=1
		local id=calls
		return function() table.insert(cleaned,id) end
	end
	wrapped=bridge.react.useEffect(effect)
	assert(bridge.react.useEffect(effect)==wrapped)
	assert(bridge.react.useCallback(effect)==effect)
	local a,b=wrapped(),wrapped()
	b()
	a()
	assert(calls==2 and cleaned[1]==2 and cleaned[2]==1)
	bridge.destroy()
	wrapped()
	b()
	assert(calls==2 and #cleaned==2)
end
do
	-- Model the native commit boundary separately from source hook calls.
	local current, bridge, render
	local function inputs(_, vector) return vector end
	bridge = require(runtime.SourceReact).create({
		useRef=function() current.refs+=1 return current.ref end,
		useLayoutEffect=function(fn) current.effects+=1 current.commit=fn end,
		useMemo=inputs,
		useEffect=inputs,
	},function(tag) return tag end,nil)
	local function fiber() return {refs=0,effects=0,ref={}} end
	local function noop() end
	local function memo(value)
		return ops.callWithArray(bridge.react.useMemo,nil,noop,{value},1)
	end
	local component=ops.functionSlots(function(_,_,p)
		local first=memo(p.a)
		assert(bridge.react.useEffect(noop)==nil)
		if p.nested then
			local outer=current
			current=p.nested
			render({a=5,b=6})
			current=outer
		end
		if p.fail then error(p.fail,0) end
		local last=memo(p.b)
		current.first,current.last=first,last
	end,"Fixture",1,"ordinary")
	render=bridge.nativeElement(component,{})
	local outer,inner=fiber(),fiber()
	current=outer
	render({a=1,b=2,nested=inner})
	assert(outer.refs==1 and outer.effects==1 and inner.refs==1 and inner.effects==1)
	local first,last=outer.first,outer.last
	inner.commit()
	outer.commit()
	render({a=3,b=2})
	assert(outer.first~=first and outer.last==last)
	local reason={}
	local ok,err=pcall(render,{a=4,b=9,fail=reason})
	assert(not ok and err==reason)
	render({a=1,b=2})
	assert(outer.first==first and outer.last==last)
	local nested=inner.first
	render({a=1,b=8,nested=inner})
	assert(inner.first==nested and outer.first==first and outer.last~=last)
	outer.commit()
	local committed=outer.ref.current
	render({a=6,b=7})
	bridge.destroy()
	outer.commit()
	assert(outer.ref.current==committed)
end
do
	local build=ops.computedShape(3)
	local first=build({"x",1,"y",2,"z",3})
	ops.remove(first,"x")
	ops.set(first,"other",4)
	local nextValue=build({"x",5,"y",false,"z",nil})
	assert(nextValue.x==5 and nextValue.y==false and records.hasOwn(nextValue,"z"))
	assert(table.concat(ops.keys(nextValue),",")=="x,y,z")
	local flipped=build({"y",1,"x",2,"z",3})
	assert(table.concat(ops.keys(flipped),",")=="y,x,z")
	local collision=build({"y",1,"x",false,"y",nil})
	assert(records.hasOwn(collision,"y") and collision.y==nil and #ops.keys(collision)==2)
	local symbol=require(runtime.SourceSymbols).Symbol.iterator
	local special=build({"x",1,symbol,2,"__proto__",3})
	assert(ops.get(special,symbol)==2 and ops.get(special,"__proto__")==3)
	assert(build({"y",10,"x",11,"z",12}).x==11 and flipped.x==2)
end
do
	local shadow = ops.object()
	local inherited = ops.get(shadow,"hasOwnProperty")
	assert(type(inherited)=="function")
	ops.define(shadow,"hasOwnProperty",nil)
	assert(ops.get(shadow,"hasOwnProperty")==nil)
	local stepShadow = ops.readEntries(shadow)
	ops.remove(shadow,"hasOwnProperty")
	local name,method = stepShadow()
	assert(name=="hasOwnProperty" and method==inherited and ops.get(shadow,name)==inherited)
	local parent = ops.object()
	ops.define(parent,name,false)
	ops.setPrototype(shadow,parent)
	assert(ops.get(shadow,name)==false and ops.get(shadow,"__proto__")==parent)
	local make = records.literalShape({"x","10","2","missing"})
	local a, b = make({x=1}), make({x=2})
	local keys = records.iterationKeys(a)
	assert(table.isfrozen(keys) and keys == records.iterationKeys(b))
	assert(table.concat(keys,",") == "2,10,x,missing")
	local step = ops.readEntries(a)
	ops.remove(a,"x")
	rawset(a,"x","untracked")
	ops.define(a,"new",true)
	assert(step()=="2" and step()=="10")
	local k,v = step()
	assert(k=="x" and v==nil and step()=="missing" and step()==nil)
	assert(table.concat(records.iterationKeys(a),",")=="2,10,missing,new")
	assert(table.concat(records.iterationKeys(b),",")=="2,10,x,missing")
	local runs = 0
	local build = ops.recordBuilder(ops,function(o,_,_,owner)
		runs+=1
		local result = o.object()
		for name,value in o.readEntries(owner) do o.set(result,name,o.truthy(value)) end
		return result
	end)
	assert(build(nil,nil,b).x and build(nil,nil,b).x and runs==1)
	ops.set(b,"x",false)
	assert(not build(nil,nil,b).x and runs==2)
	ops.set(b,"x",b)
	assert(build(nil,nil,b).x and build(nil,nil,b).x and runs==4)
	ops.defineAccessor(b,"x",ops.functionSlots(function() return false end,"",0,"method"),nil,true,true)
	assert(not build(nil,nil,b).x and not build(nil,nil,b).x and runs==6)
end
do
	local obj = ops.object()
	ops.define(obj,"first",nil)
	ops.define(obj,"second",2)
	ops.define(obj,"last",false)
	ops.define(obj,"7",7)
	local step = ops.readEntries(obj)
	assert(step()=="7")
	local key,v = step()
	assert(key=="first" and v==nil)
	local reads = 0
	ops.defineAccessor(obj,"second",ops.functionSlots(function(owner)
		assert(owner==obj)
		reads+=1
		return 19
	end,"",0,"method"),nil,true,true)
	assert(reads==0)
	key,v=step()
	assert(key=="second" and v==19 and reads==1)
	ops.define(obj,"new",true)
	ops.remove(obj,"last")
	key,v=step()
	assert(key=="last" and v==nil and step()==nil)
	local attempts = 0
	local test = ops.functionValue(function(_,args)
		attempts+=1
		return type(args[2])=="number"
	end,"test",2,"ordinary","st",nil,true)
	local data=ops.object()
	ops.define(data,"a",4)
	ops.define(data,"b",false)
	local function run()
		local result={}
		for k,value in ops.readEntries(data,test) do result[k]=value end
		return result
	end
	assert(run().a==4 and attempts==2)
	ops.set(data,"a",9)
	assert(run().a==9 and attempts==2)
	ops.set(data,"b",6)
	assert(run().b==6 and attempts==3)
	local release = ops.registerCall(test,function() return false end)
	assert(next(run())==nil)
	release()
	assert(run().b==6 and attempts==3)
end
do
	local deps={Object=require(runtime.SourceObjects),String=require(runtime.SourceValues).String,keys=ops.object()}
	ops.define(deps.keys,"code","data-id")
	local left,right,shared=ops.object(),ops.object(),ops.object()
	ops.define(left,"index",3)
	ops.define(shared,"data-active","")
	local choose=ops.dataMapping(ops.functionSlots(function() return shared end,"choose",1,"method"),deps,"","",false)
	local format=ops.dataMapping(ops.functionSlots(function(_,_,value)
		local out=ops.object()
		ops.define(out,ops.get(deps.keys,"code"),ops.callSlots(deps.String,nil,1,value))
		return out
	end,"format",1,"arrow"),deps,"keys","code",true)
	ops.define(right,"choose",choose)
	ops.define(right,"format",format)
	local calls=0
	local project=ops.recordBuilder(ops,function(o,_,_,a,b)
		calls+=1
		local out=o.object()
		for _,name in {"choose","format"} do
			local part=o.callSlots(o.get(b,name),b,1,o.get(a,"index"))
			if o.binary("!=",part,require(runtime.Nulls).value) then
				local object=o.untracked(deps.Object,deps)
				o.callSlots(o.get(object,"assign"),object,2,out,part)
			end
		end
		return out
	end)
	local function run() return project(nil,nil,left,right) end
	assert(run()["data-id"]=="3" and run()["data-active"]=="" and calls==1,"missing projection reuse")
	ops.set(shared,"data-active","yes")
	assert(run()["data-active"]=="yes" and calls==2)
	ops.set(deps.keys,"code","other")
	assert(run().other=="3" and calls==3)
	local release=ops.registerCall(format,function() return shared end)
	assert(run().other==nil and run().other==nil and calls==5)
	release()
	assert(run().other=="3" and calls==5)
	local reads=0
	ops.defineAccessor(deps.keys,"code",ops.functionSlots(function() reads+=1;return "new" end,"get",0,"method"),nil,true,true)
	assert(run().new=="3" and run().new=="3" and reads==2 and calls==7)
end
do
	-- Per-entry reuse preserves collision order, undefined presence, mapping
	-- dependencies and the first observable effect in a changed iteration.
	local a,b=ops.object(),ops.object()
	local deps={Object=require(runtime.SourceObjects)}
	local shared=records.adopt({same="mapped"},{"same","missing"})
	local map=ops.dataMapping(ops.functionSlots(function() return shared end,"map",1,"arrow"),deps,"","",false)
	ops.define(a,"x",1)
	ops.define(a,"y",2)
	ops.define(a,"z",3)
	ops.define(b,"y",map)
	local steps=""
	local project=ops.recordBuilder(ops,function(o,_,_,input,options)
		local out=o.object()
		for key,value in o.readEntries(input,nil,true) do
			steps..=key
			local mapper=o.get(options,key)
			if mapper then
				local data=o.callSlots(mapper,options,1,value)
				local object=o.untracked(deps.Object,deps)
				o.callSlots(o.get(object,"assign"),object,2,out,data)
			else
				o.set(out,key,value)
				o.set(out,"same",value)
			end
		end
		return out
	end)
	local function build(expected)
		steps=""
		local result=project(nil,nil,a,b)
		assert(steps==expected,steps.." expected "..expected)
		return result
	end
	local first=build("xyz")
	ops.set(first,"z",88)
	ops.set(a,"x",4)
	local second=build("x")
	assert(second.same==3 and second.z==3 and records.hasOwn(second,"missing"))
	ops.remove(a,"z")
	assert(build("").same=="mapped")
	ops.set(shared,"same","changed")
	assert(build("y").same=="changed")
	ops.remove(a,"x")
	ops.define(a,"x",4)
	assert(build("").same==4)
	local release=ops.registerCall(map,function()
		ops.set(a,"x",42)
		return shared
	end)
	assert(build("yx").x==42)
	release()
	ops.remove(b,"y")
	assert(build("yx").y==2)
end
do
	-- Interleaved consumers can reuse an older proof, but each result must
	-- be independent and a changed mapper must invalidate every affected hit.
	local runs = 0
	local project = ops.recordBuilder(ops,function(o,_,_,a,b)
		runs += 1
		local out = o.object()
		o.set(out,"id",o.get(a,"id"))
		o.set(out,"flag",o.get(b,"flag"))
		return out
	end)
	local first, second = ops.object(),ops.object()
	ops.define(first,"flag",true)
	ops.define(second,"flag",false)
	local function read(id, options)
		return project(nil,nil,records.adopt({id=id},{"id"}),options)
	end
	local original = read(1,first)
	ops.set(original,"flag",false)
	assert(not read(1,second).flag and read(1,first).flag and runs == 2)
	for id=2,7 do assert(read(id,first).id == id) end
	assert(read(1,first).flag and runs == 8)
	read(8,first)
	assert(read(1,first).flag and runs == 9)
	assert(not read(1,second).flag and runs == 10, "oldest proof was not evicted")
	ops.set(first,"flag",false)
	assert(not read(1,first).flag and runs == 11)
	local reads = 0
	ops.defineAccessor(first,"flag",ops.functionSlots(function()
		reads += 1
		return reads == 1
	end,"get",0,"method"),nil,true,true)
	assert(read(1,first).flag and not read(1,first).flag and reads == 2 and runs == 13)
end
do
	local executions, effects = 0,0
	local left, right = ops.object(),ops.object()
	ops.define(left,"a",false)
	ops.define(left,"b",nil)
	local constant = ops.nullReturn(ops.functionSlots(function() return require(runtime.Nulls).value end,"",0,"arrow"),"always")
	ops.define(right,"fn",constant)
	local project = ops.recordBuilder(ops,function(o,_,_,a,b)
		executions += 1
		local out = o.object()
		for _,k in o.keys(a) do
			local v = o.get(a,k)
			o.callSlots(o.get(b,"fn"),b,1,v)
			o.set(out,k,v)
		end
		return out
	end)
	local function run() return project(nil,nil,left,right) end
	local initial = run()
	ops.set(initial,"a",123)
	local nextResult = run()
	assert(initial ~= nextResult and nextResult.a == false and executions == 1 and records.hasOwn(nextResult,"b"))
	ops.set(left,"a",-0.0)
	assert(1/run().a == -math.huge and executions == 2)
	ops.set(left,"a",0)
	assert(1/run().a == math.huge and executions == 3)
	ops.remove(left,"a")
	ops.define(left,"a",0)
	assert(ops.keys(run())[1] == "b" and executions == 4)
	local release = ops.registerCall(constant,function() effects+=1 end)
	run();run()
	assert(effects == 4 and executions == 6)
	release()
	ops.set(right,"fn",ops.functionSlots(function() effects += 1 end,"",1,"arrow"))
	run();run()
	assert(effects == 8 and executions == 8)
	ops.set(right,"fn",constant)
	ops.defineAccessor(left,"a",ops.functionSlots(function() effects+=1;return 9 end,"",0,"method"),nil,true,true)
	assert(run().a == 9 and run().a == 9 and effects == 10)
end
do
	local calls = 0
	local function state(x,y,mode)
		return records.adopt({x=x,y=y,mode=mode},{"x","y","mode"})
	end
	local apply = ops.recordBuilder(ops,function(o,_,_,a)
		calls += 1
		local out,mode = o.object(),o.get(a,"mode")
		local x = o.get(a,"x")
		if o.strictEqual(mode,"index") then o.set(out,"v",o.get(x,0))
		elseif o.strictEqual(mode,"identity") then o.set(out,"v",o.strictEqual(x,o.get(a,"y")))
		else o.set(out,"v",o.truthy(x)) end
		return out
	end)
	local x,y = arrays.adopt({1},1),arrays.adopt({2},1)
	assert(apply(nil,nil,state(x,y,"opaque")).v)
	assert(apply(nil,nil,state(y,x,"opaque")).v and calls == 1)
	assert(not apply(nil,nil,state(false,x,"opaque")).v and calls == 2)
	assert(apply(nil,nil,state(x,y,"index")).v == 1)
	arrays.set(x,0,5)
	assert(apply(nil,nil,state(x,y,"index")).v == 5)
	assert(apply(nil,nil,state(x,x,"identity")).v and not apply(nil,nil,state(x,y,"identity")).v)
	assert(calls == 6)
end
do
	local function deps(...) return arrays.adopt({...},select("#",...)) end
	local equal = ops.equalHookInputs
	local token = {}
	assert(equal(deps(nil,false,token,0/0),deps(nil,false,token,0/0)))
	assert(not equal(deps(token),deps({})))
	assert(not equal(deps(0),deps(-0.0)))
	assert(equal(deps(1),deps(1,2)) and equal(deps(1,2),deps(1)))
	assert(equal(arrays.literal({1,nil,3},3,{1}),deps(1,nil,3)))
	local current,previous = deps(1,2),deps(1,9)
	local reads = 0
	local release = ops.registerObject(current,{
		hasOwn=function(_,key) return key == "0" end,
		get=function()
			reads += 1
			arrays.setLength(current,1)
			return 1
		end,
	})
	assert(equal(current,previous) and reads == 1)
	release()
	assert(not equal(deps(2),current))
	local fn = ops.functionSlots(function(receiver,_,...)
		assert(receiver == nil and select("#",...) == 3)
		return select(2,...)
	end,"callback",3,"method")
	assert(ops.invokeHook(fn,nil,false,nil) == false)
	local fallback = ops.functionValue(function(_,args) return arrays.length(args) end,"rest",0,"arrow")
	assert(ops.invokeHook(fallback,nil,2,nil) == 3)
	local ref, commit = {},nil
	local bridge = require(runtime.SourceReact).create({
		useRef=function() return ref end,
		useLayoutEffect=function(callback) commit=callback end,
		useMemo=function(_,inputs) return inputs end,
	},nil,nil)
	local function render(v) return bridge.react.useMemo(fn,deps(v)) end
	local original = render(1)
	commit()
	assert(render(2) ~= original)
	assert(render(1) == original, "discarded render replaced committed dependencies")
	local changed = render(2)
	commit()
	assert(render(2) == changed)
	local function vector(...)
		local values = {...}
		local result = ops.callWithArray(bridge.react.useMemo,bridge.react,fn,values,select("#",...))
		assert(not arrays.owns(values))
		return result
	end
	assert(vector(2,3) == changed)
	local literal = vector(3,nil,0/0,-0.0)
	commit()
	assert(vector(3,nil,0/0,-0.0) == literal)
	assert(vector(3,nil,0/0,0) ~= literal)
	assert(vector() == literal and render(3) == literal)
	local dynamic = render(8)
	commit()
	assert(vector(8) == dynamic and vector(3) ~= literal)
	local custom = ops.functionSlots(function(owner,_,arg,list)
		assert(owner == bridge and arg == fn and arrays.owns(list))
		assert(arrays.length(list) == 3 and arrays.has(list,2) and list[1] == false)
		return list
	end,"useMemo",2,"method")
	local input = {false,2}
	assert(ops.callWithArray(custom,bridge,fn,input,3) == input)
	local releaseHook = ops.registerCall(bridge.react.useMemo,function(_,owner,args)
		assert(owner == bridge and arrays.owns(args[2]) and arrays.length(args[2]) == 0)
		return 11
	end)
	assert(ops.callWithArray(bridge.react.useMemo,bridge,fn,{},0) == 11)
	releaseHook()
	bridge.destroy()
	assert(not pcall(vector,1))
	local effectRef, commitEffect, pending = {}, nil, nil
	local effects = require(runtime.SourceReact).create({
		useRef=function() return effectRef end,
		useLayoutEffect=function(callback,inputs) commitEffect=callback pending=inputs[1] end,
		useEffect=function(_,inputs) return inputs end,
	},nil,nil)
	local function effect(...)
		return ops.callWithArray(effects.react.useEffect,nil,fn,{...},select("#",...))
	end
	local first = effect(1,nil)
	commitEffect()
	assert(effect(1,nil) == first and pending == effectRef.current)
	assert(effect(1,nil,3) == first and pending ~= effectRef.current)
	commitEffect()
	assert(effect(1,nil,4) ~= first)
	local dynamicDeps = deps(1,nil,3)
	assert(effects.react.useEffect(fn,dynamicDeps) == first and pending ~= effectRef.current)
	commitEffect()
	arrays.set(dynamicDeps,2,9)
	assert(effect(1,nil,9) == first and pending ~= effectRef.current)
	commitEffect()
	arrays.set(dynamicDeps,2,10)
	assert(effect(1,nil,10) ~= first)
	effects.destroy()
end
do
	local read = ops.readPattern({"a","missing","a"},true)
	local obj = ops.object()
	ops.define(obj,"a",false)
	ops.define(obj,"extra",nil)
	local values = table.pack(read(obj))
	assert(values.n == 4 and values[1] == false and values[2] == nil and values[3] == false)
	assert(records.hasOwn(values[4],"extra") and not records.hasOwn(values[4],"a"))
	local symbol = require(runtime.SourceSymbols).Symbol("rest")
	ops.define(obj,symbol,false)
	ops.define(obj,"last",42)
	rawset(obj,"internal",1)
	local _, _, _, filtered = read(obj)
	assert(filtered[symbol] == false and filtered.last == 42 and filtered.internal == nil)
	assert(records.hasOwn(filtered,"extra") and not records.hasOwn(filtered,"a"))
	local withoutSymbol = ops.objectRest(obj,{symbol})
	assert(not records.hasOwn(withoutSymbol,symbol) and withoutSymbol.a == false)
	local shared = ops.objectRest(obj,{"absent"})
	ops.define(shared,"out",true)
	ops.define(obj,"source",true)
	assert(not records.hasOwn(obj,"out") and not records.hasOwn(shared,"source"))
	assert(shared[symbol] == false and shared ~= obj)
	ops.define(obj,"a",12)
	assert(read(obj) == 12)
	local calls = 0
	ops.defineAccessor(obj,"a",ops.functionValue(function()
		calls += 1
		return calls
	end,"get",0,"method"),nil,true,true)
	local first, _, last, tail = read(obj)
	assert(first == 1 and last == 2 and calls == 2 and tail ~= values[4])
	local inherited = ops.readPattern({"constructor","toString","missing"},false)
	assert(inherited(props) == ops.get(props,"constructor"))
	assert(not pcall(read,nil))
end
do
	local html = require(runtime.Html)
	local fake = {createElement = function(tag, config) return {type=tag, props=config} end}
	local create = html.create(fake, nil, {sourceElements=true})
	local config = {key="test", className="first", ["aria-checked"]=false, children="text"}
	local element = create("div",config)
	config.className = "changed"
	config.children = nil
	local info = html.sourceInfo(element)
	assert(info == html.sourceInfo(element) and info.key == "test")
	assert(records.owns(info.props) and not records.hasOwn(info.props,"key"))
	assert(info.props.className == "first" and info.props.children == "text")
	assert(info.props["aria-checked"] == false and not records.owns(config))
	local clone = html.cloneElement(fake,create,element,{className="second"})
	assert(html.sourceInfo(clone).props.className == "second" and info.props.className == "first")
	assert(html.sourceInfo(create("div",{}, "child")).props.children == "child")
end
do
	local html = require(runtime.Html)
	local host = html.toHostProps({
		["aria-checked"] = false, ["data-state"] = false, ["aria-expanded"] = true,
		["data-hidden"] = require(runtime.Nulls).value, disabled = false, checked = true,
	}, "input")
	local attrs = host.attributes
	assert(attrs["aria-checked"] == "false" and attrs["data-state"] == "false")
	assert(attrs["aria-expanded"] == "true" and attrs["data-hidden"] == nil)
	assert(attrs.disabled == nil and attrs.checked == "")
end
do
	local make = ops.literalShape({"x", "a", "y"})
	local first, second = make({x=1,y=3}), make({x=4,y=6})
	assert(records.hasOwn(first, "a") and records.hasOwn(second, "a"))
	ops.define(first, "b", true)
	ops.remove(first, "x")
	ops.remove(second, "y")
	ops.define(second, "a", 9)
	assert(first.y == 3 and first.a == nil and second.x == 4 and second.a == 9)
	assert(table.concat(records.ownKeys(first), ",") == "a,y,b")
	assert(table.concat(records.ownKeys(second), ",") == "x,a")
	assert(table.concat(records.ownKeys(make({})), ",") == "x,a,y")
	assert(not pcall(make, {other=true}))
end
do
	local symbol = require(runtime.SourceSymbols).Symbol("copy")
	local source, left, right = ops.object(), ops.object(), ops.object()
	ops.define(source, "first", 1)
	ops.define(source, "empty", nil)
	ops.define(source, symbol, false)
	ops.define(source, "last", 3)
	assert(ops.copyPlain(left, source) and ops.copyPlain(right, left))
	ops.define(left, "first", 2)
	ops.define(source, "extra", 4)
	ops.remove(source, "empty")
	ops.remove(left, "first")
	ops.remove(left, symbol)
	ops.remove(right, "last")
	ops.define(right, "last", 5)
	assert(source.first == 1 and source.last == 3 and ops.get(source, symbol) == false)
	assert(not records.hasOwn(source, "empty") and records.hasOwn(left, "empty"))
	assert(table.concat(records.ownKeys(left), ",") == "empty,last")
	local keys = records.ownKeys(right)
	assert(#keys == 4 and keys[1] == "first" and keys[2] == "empty" and keys[3] == "last" and keys[4] == symbol)
	assert(right.first == 1 and right.last == 5 and ops.get(right, symbol) == false)
	assert(not records.hasOwn(right, "extra") and not records.hasOwn(left, "extra"))
	local filtered = ops.object()
	assert(ops.copyPlain(filtered, right, {first=true}, true))
	assert(table.concat(records.ownKeys(filtered), ",") == "empty,last")
	assert(records.hasOwn(filtered, "empty") and filtered.last == 5)
	local merged = ops.object()
	assert(ops.copyPlain(merged, filtered))
	assert(ops.copyPlain(merged, right, {last=true}))
	assert(ops.get(merged, symbol) == false and merged.first == 1)
	ops.remove(merged, "empty")
	ops.remove(filtered, "last")
	ops.define(right, "last", 6)
	assert(records.hasOwn(filtered, "empty") and not records.hasOwn(filtered, "last"))
	assert(merged.last == 5 and not records.hasOwn(merged, "empty"))
	assert(records.hasOwn(right, "empty") and right.last == 6)
	local mergedKeys = records.ownKeys(merged)
	assert(#mergedKeys == 3 and mergedKeys[1] == "last" and mergedKeys[2] == "first" and mergedKeys[3] == symbol)
end
local equality = {__eq = function() error("Host equality invoked") end}
assert(not ops.strictEqual(setmetatable({}, equality), setmetatable({}, equality)))
assert(ops.strictEqual(0, -0.0) and not ops.strictEqual(0/0, 0/0))
assert(not ops.strictEqual(false, nil) and ops.strictEqual(props, props))
do
	local symbol = require(runtime.SourceSymbols).Symbol("id")
	local input, target = ops.object(), ops.object()
	ops.define(input, "empty", nil)
	ops.define(input, symbol, false)
	ops.define(input, "9", "nine")
	ops.define(input, "2", "two")
	ops.define(target, "original", true)
	ops.spreadObject(target, input)
	local keys = records.ownKeys(target)
	assert(keys[1] == "2" and keys[2] == "9" and keys[3] == "original" and keys[4] == "empty" and keys[5] == symbol)
	assert(records.hasOwn(target, "empty") and ops.get(target, symbol) == false)
	assert(ops.isPlain(target))
	local config = {}
	records.writeConfig(target, config, "original")
	assert(config.original == nil and config[symbol] == nil and config["2"] == "two")
	local rest = ops.objectRest(input, {"empty", symbol})
	assert(not records.hasOwn(rest, "empty") and not records.hasOwn(rest, symbol) and rest["9"] == "nine")
	local reads = 0
	ops.defineAccessor(input, "dynamic", ops.functionValue(function()
		reads += 1
		return 10
	end, "get", 0, "method"), nil, true, true)
	ops.spreadObject(target, input)
	assert(reads == 1 and target.dynamic == 10)
	assert(not ops.isPlain(input))
end
local evaluations, fallback = 0, 0
do
	local calls = 0
	local field = ops.scalarField(function(a,b,c,d)
		calls += 1
		if d then error("field failed") end
		return if a then 1/a else b
	end)
	assert(field() == nil and field() == nil and calls == 1)
	assert(field(nil,false) == false and calls == 2)
	assert(field(0,false) == math.huge and field(-0.0,false) == -math.huge and calls == 4)
	assert(field(nil,false,0/0) == false and field(nil,false,0/0) == false and calls == 5)
	assert(not pcall(field,nil,false,0/0,true))
	assert(field(nil,false,0/0) == false and calls == 6)
end
local projection = ops.functionValue(function(_, args)
	fallback += 1
	return ops.binary("/", 1, args[1])
end, "ratio", 1, "ordinary", "n", function(args)
	evaluations += 1
	return 1 / args[1]
end)
assert(projection(2) == 0.5 and projection(2) == 0.5 and evaluations == 1)
assert(projection(0) == math.huge and projection(-0.0) == -math.huge and evaluations == 3)
assert(projection("2") == 0.5 and fallback == 1)
local nan = 0/0
assert(projection(nan) ~= projection(nan) and evaluations == 4)
local checks = 0
local predicate = ops.functionValue(function(_, args)
	checks += 1
	return args[1] == "text" and ops.unary("typeof", args[2]) == "function"
end, "test", 2, "ordinary", "st")
assert(predicate("text", predicate) and predicate("text", projection) and checks == 1)
assert(not predicate("text", 10) and not predicate("text", 15) and checks == 2)
assert(not predicate("different", 10) and checks == 3)
ops.set(props, "label", "first")
ops.set(props, "1", true)
ops.set(props, "label", nil)
ops.set(props, "toString", false)
local names = ops.keys(props)
assert(#names == 3 and names[1] == "1" and names[2] == "label" and names[3] == "toString")
assert(records.hasOwn(props, "label") and ops.get(props, "toString") == false)
local inherited = ops.object()
ops.set(inherited, "other", 3)
ops.set(props, "__proto__", inherited)
assert(ops.get(props, "other") == 3 and #ops.keys(props) == 4)
local list = arrays.adopt({[1] = "a", [3] = "c"}, 4, {0, 2, 3})
do
	local rest = ops.restArguments(list,1)
	assert(arrays.length(rest)==3 and arrays.has(rest,0) and rest[2]=="c" and arrays.has(rest,2))
	arrays.set(rest,1,"changed")
	assert(list[3]=="c" and arrays.length(ops.restArguments(list,7))==0)
	local owner = ops.object()
	local collect = ops.registerNative(function(self,...)
		assert(self==owner)
		return table.pack(...)
	end,"method")
	local values = ops.callSpread(collect,owner,list)
	assert(values.n==4 and values[1]=="a" and values[2]==nil and values[3]=="c" and values[4]==nil)
	assert(ops.callSpread(collect,owner,arrays.adopt({},0)).n==0)
	assert(ops.callSpread(collect,owner,arrays.adopt({},33)).n==33)
	assert(ops.callSpread(collect,owner,"abc")[3]=="c")
	local input = arrays.adopt({1,2},2)
	local symbol = require(runtime.SourceSymbols).Symbol.iterator
	local calls = 0
	arrays.defineProperty(input,symbol,ops.registerNative(function()
		calls += 1
		return ops.iterable(arrays.adopt({false,8},2))
	end,"free"))
	local custom = ops.callSpread(collect,owner,input)
	assert(calls==1 and custom.n==2 and custom[1]==false and custom[2]==8)
	arrays.defineProperty(input,symbol,nil)
	assert(not pcall(ops.callSpread,collect,owner,input))
end
do
	local slots = table.pack(ops.unpackFixed(list, 4))
	assert(slots.n == 4 and slots[1] == "a" and slots[2] == nil and slots[3] == "c" and slots[4] == nil)
	local short = table.pack(ops.unpackFixed(arrays.adopt({false}, 1), 2))
	assert(short.n == 2 and short[1] == false and short[2] == nil)
	local symbol = require(runtime.SourceSymbols).Symbol.iterator
	local source = arrays.adopt({3,4},2)
	local cursor = ops.object()
	local calls, closes = 0, 0
	ops.define(cursor,"next",ops.registerNative(function()
		calls += 1
		return records.adopt({value = calls + 8, done = false}, {"value","done"})
	end,"free"))
	ops.define(cursor,"return",ops.registerNative(function()
		closes += 1
		return ops.object()
	end,"free"))
	arrays.defineProperty(source,symbol,ops.registerNative(function() return cursor end,"free"))
	local first, second = ops.unpackFixed(source,2)
	assert(first == 9 and second == 10 and calls == 2 and closes == 1)
	local owner = ops.object()
	local callback = ops.registerNative(function(receiver)
		assert(receiver == owner)
		return source
	end,"method")
	local function direct(fn, receiver, ...)
		assert(fn == callback and receiver == owner and select("#",...) == 2)
		return nil, false
	end
	local release = ops.registerPair(callback,direct)
	local slots = table.pack(ops.callPair(callback, owner, 2, 1, nil))
	assert(slots.n == 2 and slots[1] == nil and slots[2] == false)
	local escaped = ops.callSlots(callback, owner, 2, 1, nil)
	assert(arrays.length(escaped) == 2 and arrays.has(escaped,0) and escaped[2] == false)
	local padded = table.pack(ops.callPair(callback, owner, 2, 1))
	assert(padded.n == 2 and padded[2] == false)
	release()
	local releaseAgain = ops.registerPair(callback,direct)
	release()
	assert(select(2,ops.callPair(callback, owner, 2, false, nil)) == false)
	releaseAgain()
	local x, y = ops.callPair(callback,owner,0)
	assert(x == 11 and y == 12 and calls == 4 and closes == 2)
	arrays.defineProperty(source,symbol,nil)
	assert(not pcall(ops.unpackFixed,source,2))
end
assert(ops.get(list, 0) == "a" and ops.get(list, 1) == nil and ops.get(list, 2) == "c")
assert(ops.get(list, 3) == nil and arrays.has(list, 3))
local method = ops.registerNative(function(self, ...) return self, select("#", ...) end, "method", "count", 0)
local receiver, count = ops.call(method, props, list)
assert(receiver == props and count == 4)
assert(not pcall(ops.call, function() end, props, list))
local parent = ops.object()
ops.define(parent, "key", 42)
local child = ops.object(parent)
assert(ops.get(child, "key") == 42)
ops.define(child, "key", nil)
assert(records.hasOwn(child, "key") and ops.get(child, "key") == nil)
assert(ops.get(parent, "missing") == nil)
assert(ops.get(parent, "__proto__") == ops.getPrototype(parent))
local getter = ops.functionValue(function(receiver) return receiver end, "identity", 0, "method")
local functions = require(runtime.FunctionValues)
do
	local states = require(runtime.SourceFunctionStates)
	local properties = require(runtime.Properties)
	local method = ops.functionSlots(function(owner, _, a) return owner == props and a end, "read", 1, "method")
	assert(functions.isSource(method))
	assert(functions.invokeSlots(method, props, 17) == 17)
	assert(functions.invokePacket(method, props, "method", {18}, 1, true, true) == 18)
	assert(not states[method].entry and not rawget(states[method], "properties"))
	assert(properties.has("name", method) and not properties.has("prototype", method))
	assert(not pcall(properties.register, method, function() return false end))
	functions.setDisplayName(method, "reader")
	assert(functions.displayName(method) == "reader" and ops.get(method, "displayName") == "reader")
	assert(ops.remove(method, "displayName") and not properties.has("displayName", method))
	assert(functions.displayName(method) == nil and functions.name(method) == "read")
	local inferred = ops.functionSlots(function() end, "", 0, "arrow")
	assert(ops.namedValue(inferred, "x", "get ") == inferred)
	assert(not rawget(states[inferred], "properties"))
	local descriptor = ops.getOwnPropertyDescriptor(inferred, "name")
	assert(ops.get(descriptor, "value") == "get x" and ops.get(descriptor, "configurable"))
	assert(not ops.get(descriptor, "enumerable") and not ops.get(descriptor, "writable"))
	ops.namedValue(inferred, "renamed")
	assert(functions.name(inferred) == "renamed")
	ops.defineDataProperty(inferred, "name", "fixed", false, false, false)
	assert(not pcall(ops.namedValue, inferred, "denied"))
end
local ctor = ops.functionValue(function() end, "Example", 2, "ordinary")
local instance = ops.construct(ctor, arrays.adopt({}, 0))
local prototype = ops.get(ctor, "prototype")
assert(ops.getPrototype(instance) == prototype and ops.get(prototype, "constructor") == ctor)
assert(functions.name(ctor) == "Example" and functions.length(ctor) == 2)
assert(not pcall(ops.set, ctor, "name", "changed"))
assert(ops.remove(ctor, "name") and not functions.hasOwn(ctor, "name"))
functions.setProperty(ctor, "label", "test")
assert(ops.get(ctor, "label") == "test" and ops.keys(ctor)[1] == "label")
assert(not functions.hasOwn(getter, "prototype") and functions.name(getter) == "identity")
local arrow = ops.functionValue(function(receiver) return receiver end, "", 0, "arrow")
assert(ops.call(arrow, props, arrays.adopt({}, 0)) == nil)
assert(not functions.hasOwn(arrow, "prototype") and not pcall(ops.construct, arrow, arrays.adopt({}, 0)))
records.defineDescriptor(parent, "owner", {kind = "accessor", get = getter, enumerable = true, configurable = false})
assert(ops.get(child, "owner") == child)
assert(not pcall(ops.define, parent, "owner", false))
table.freeze(parent)
assert(ops.get(parent, "key") == 42 and not pcall(ops.define, parent, "key", 0))
local binding = ops.binding("const", "x")
assert(not pcall(ops.read, binding))
ops.initialize(binding, false)
assert(ops.read(binding) == false and not pcall(ops.initialize, binding, 2))
local function charCodeAt(subject, index)
	return ops.call(ops.get(subject, "charCodeAt"), subject, arrays.adopt({index}, 1))
end
assert(charCodeAt("onClick", 2) == 67 and charCodeAt("😀", 1) == 0xDE00)
local missing = charCodeAt("", 0)
assert(missing ~= missing)
local positional = ops.functionValue(function(receiver, slots)
	assert(receiver == 7 and not arrays.owns(slots))
	return slots[3]
end, "fixed", 3, "ordinary", nil, nil, true)
assert(ops.callPositional(positional, 7, {1, nil, 42}, 3) == 42)
local observing = ops.functionValue(function(_, slots)
	assert(arrays.owns(slots) and arrays.length(slots) == 3)
	return slots[1]
end, "observing", 1, "ordinary")
assert(ops.callPositional(observing, nil, {false}, 3) == false)
assert(ops.callPositional(function(...) return select("#", ...) end, nil, {1}, 4) == 4)
assert(ops.callPositional(ops.get("abc", "charCodeAt"), "abc", {1}, 1) == 98)
local slots = ops.functionSlots(function(receiver, target, a, b, c)
	assert(receiver == 42 and target == nil and a == nil and b == false)
	return c
end, "read", 3, "method")
assert(ops.callSlots(slots, 42, 3, nil, false, 5) == 5)
assert(slots(42, nil, false, 7) == 7)
assert(ops.call(slots, 42, arrays.adopt({nil, false, 8}, 3)) == 8)
assert(ops.callSlots(observing, nil, 3, false, nil, nil) == false)
local count = function(...) return select("#", ...) end
assert(ops.callSlots(count, nil, 3, 1, nil, nil) == 3)
assert(ops.callSlots(count, nil, 1, 1, 2) == 1)
assert(ops.callSlots(count, nil, 1) == 1)
local arrow = ops.functionSlots(function(receiver, target, v)
	assert(receiver == nil and target == nil)
	return v
end, "lexical", 1, "arrow")
assert(ops.callSlots(arrow, 42, 1, 23) == 23)
local ctor
ctor = ops.functionSlots(function(receiver, target, v)
	assert(target == ctor)
	ops.set(receiver, "field", v)
end, "Example", 1, "ordinary")
assert(ops.construct(ctor, arrays.adopt({11}, 1)).field == 11)
assert(ops.callSlots(ops.get("abc", "charCodeAt"), "abc", 1, 2) == 99)
return true
