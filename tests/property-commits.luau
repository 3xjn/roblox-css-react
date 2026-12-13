--!optimize 2
-- Exercise the actual reconciler config and tree controller with a recording host.
local runtime = game.ReplicatedStorage.RobloxStylingDemo
local host = require(runtime.CssReact.ReconcilerHost)
local config = host.createConfig()
local html = require(runtime.CssReact.Html)
local writes, moves, orders, mounted = {},0,0,{}
local native = {}
function native:add(props,parent)
	local node = {tag=props.tag,props=props,parent=parent,gui=Instance.new("Frame")}
	mounted[node] = true
	return node
end
function native:remove(node)
	mounted[node] = nil
	node.gui:Destroy()
end
function native:reorder(node,children)
	orders+=1
	if node then node.children=children end
end
function native:update(node,props)
	table.insert(writes,node)
	node.props=props
end
function native:setId(node,id) node.id=id end
function native:reparent(node,parent) node.parent=parent moves+=1 end
function native:getGuiObject(node) return node.gui end
function native:subscribeScene() return function() end end
function native:destroy() for node in mounted do node.gui:Destroy() end end
local root = host.createContainer(native,error)
local calls = {}
local function binder(name)
	return function()
		table.insert(calls,name)
		return function() table.insert(calls,"-"..name) end
	end
end
local function add(tag,parent,props)
	local node = config.createInstance(tag,props or {},root)
	config.appendChild(parent or root,node)
	return node
end
local function update(node,props)
	local payload=config.prepareUpdate(node,node.props.tag,{},props)
	assert(payload)
	config.commitUpdate(node,payload)
end
local function commit(full)
	local before=orders
	assert(host.commit(root))
	assert((orders>before)==full,"wrong commit mode")
end
local ok,why=pcall(function()
	local a=add("div")
	local b=add("div",a,{id="old",style=html.normalizeStyle({width="50%"})})
	local c=add("div",a,{bindTarget=binder("first")})
	commit(true)
	local function get(node) return root.controller.getNode(node.key) end
	local x,y,z=get(a),get(b),get(c)
	local second=binder("second")
	update(c,{bindTarget=second})
	commit(false)
	assert(#writes==0 and table.concat(calls,",")=="first,-first,second")
	update(c,{bindTarget=second,className="active"})
	local attrs={role="group"}
	update(b,{attributes=attrs})
	attrs.role="changed"
	commit(false)
	assert(#writes==2 and writes[1]==y and writes[2]==z and moves==0)
	assert(#y.props.inlineStyle.declarations==0 and y.props.attributes.role=="group")
	assert(get(b)==y and get(c)==z and y.parent==x and z.parent==x)
	config.insertBefore(a,c,b)
	commit(true)
	assert(x.children[1]==z and x.children[2]==y)
	config.appendChild(c,b)
	commit(true)
	assert(get(b)==y and y.parent==z)
	local text=config.createTextInstance("A",root)
	config.appendChild(b,text)
	commit(true)
	assert(y.props.text=="A")
	update(b,{id="new"})
	commit(true)
	assert(y.props.text=="A" and y.id=="new")
	config.commitTextUpdate(text,"A","B")
	commit(true)
	assert(y.props.text=="B")
	config.removeChild(b,text)
	commit(true)
	assert(y.props.text=="")
	local label=add("label",a,{bindTarget=binder("label")})
	commit(true)
	update(b,{labelable=true})
	commit(true)
	assert(#root.elements==1)
	config.removeChild(a,label)
	commit(true)
	update(b,{labelable=true,text="updated"})
	commit(false)
	assert(y.props.text=="updated")
	config.clearContainer(root)
	commit(true)
	assert(not next(mounted) and not get(b))

	-- A passive element can be observed through a sibling or ancestor ref.
	-- Its DOM identity must survive both property and structural commits.
	local dom = require(runtime.CssReact.DomElements)
	local created, released = 0, 0
	local function createTarget(view,context,tag)
		created += 1
		local boundary = dom.create(view,context,{tag=tag})
		return {release=function()
			released += 1
			boundary.release()
		end}
	end
	local realm = {sourceElements=true,createTarget=createTarget}
	local function passive(class)
		return html.toHostProps({className=class},"div",realm)
	end
	local first, second = add("div",nil,passive("a")), add("div",nil,passive("b"))
	commit(true)
	local left, right = get(first).gui,get(second).gui
	local original, other = dom.fromNative(left),dom.fromNative(right)
	assert(original and other and original~=other and created==2)
	assert(config.prepareUpdate(first,"div",{},passive("a"))==nil)
	update(first,passive("changed"))
	commit(false)
	config.insertBefore(root,second,first)
	commit(true)
	assert(dom.fromNative(left)==original and dom.fromNative(right)==other and released==0)
	assert(passive("a").bindTarget~=html.toHostProps({},"span",realm).bindTarget)
	realm.createTarget=function(...) return createTarget(...) end
	update(first,passive("changed"))
	commit(false)
	assert(dom.fromNative(left)~=original and dom.fromNative(right)==other and created==3 and released==1)
	config.clearContainer(root)
	commit(true)
	assert(released==3 and not next(mounted))

	local ops = require(runtime.CssReact.SourceOperations)
	local target = require(runtime.CssReact.Target)
	local events, constructed, activate = {}, 0, nil
	local environment = {
		sourceElements=true,
		pointerEvent=ops.functionSlots(function(_,_,kind,init)
			assert(kind=="click" and init.clientX==12 and init.clientY==34)
			constructed += 1
		end,"PointerEvent",2,"ordinary"),
		bindSourceButton=function(_,options)
			activate=options.onActivated
			return {setDisabled=function() end,destroy=function() activate=nil end}
		end,
	}
	local function buttonProps(callback)
		return html.toHostProps({onClick=callback},"button",environment)
	end
	local button = Instance.new("TextButton")
	local bind = buttonProps(nil).bindTarget
	local dispose = bind(button)
	local input = {Position=Vector3.new(12,34,0)}
	activate(input)
	assert(constructed==0)
	local handler = ops.functionSlots(function(_,_,event)
		assert(event.type=="click" and not event.defaultPrevented)
		event.preventDefault()
		table.insert(events,event)
	end,"handler",1,"arrow")
	assert(target.update(bind,buttonProps(handler).bindTarget))
	activate(input)
	activate(input)
	assert(constructed==2 and #events==2 and events[1]~=events[2])
	assert(events[1].nativeEvent~=events[2].nativeEvent and events[1].defaultPrevented)
	assert(target.update(bind,buttonProps(nil).bindTarget))
	activate(input)
	assert(constructed==2 and #events==2)
	dispose()
	button:Destroy()
	assert(not activate)
end)
host.destroy(root)
assert(ok,why)
return {orders=orders,writes=#writes,moves=moves,refs=table.concat(calls,",")}
