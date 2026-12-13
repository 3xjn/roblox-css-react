--!optimize 2
-- Run on a Studio gallery client. Use the same HTML source gateway as the app.
local runtime = game.ReplicatedStorage.RobloxStylingDemo
local css = require(runtime.Css)
local html = require(runtime.CssReact.Html)
local snapshots = require(runtime.CssReact.InlineSnapshots)
local styles = require(runtime.CssReact.StyleObjects)
local ops = require(runtime.CssReact.SourceOperations)
local create = html.create({createElement = function(_, props) return props end}, nil, {sourceElements = true})
local cases = 0
local function read(style)
	local host = create("div", {style = style})
	local inline = snapshots.fromStyle(host.style)
	cases += 1
	return inline
end
local function check(style)
	local inline = read(style)
	local reference = css.InlineStyle.copy(styles.toInline(html.normalizeStyle(style)))
	assert(css.InlineStyle.equal(inline, reference), "stale declaration " .. cases)
	return inline
end

local shape = ops.computedShape(3)
local function projected(width, name)
	return shape({"width", width, "marginLeft", 2, name, "absolute"})
end
local initial = check(projected("10%", "position"))
for i=1,8 do check({marginLeft=100+i}) end
local nextRecord = projected("20%", "position")
local changed = check(nextRecord)
assert(changed.declarations[2]==initial.declarations[2], "Stable declaration lost after scalar eviction")
assert(changed.declarations[1]~=initial.declarations[1])
ops.set(nextRecord,"marginLeft",nil)
assert(#check(nextRecord).declarations==2)
ops.remove(nextRecord,"width")
ops.define(nextRecord,"width","30%")
assert(check(nextRecord).declarations[2].property=="width")
assert(check(projected("40%","--position")).declarations[3].property=="--position")
local dynamic=projected("50%","position")
check(dynamic)
local reads=0
ops.defineAccessor(dynamic,"width",ops.functionSlots(function()
	reads+=1
	return reads.."%"
end,"get",0,"method"),nil,true,true)
assert(read(dynamic).declarations[1].value=="1%" and read(dynamic).declarations[1].value=="2%" and reads==2)
local style = ops.object()
ops.define(style, "transform", "translateX(50%) rotate(45deg)")
ops.define(style, "width", "10%")
ops.define(style, "zIndex", 0)
local first = check(style)
assert(snapshots.copy(first) == first and table.isfrozen(first.declarations))
assert(not pcall(function() first.declarations[1].tokens[1].children[1].value = "60" end))
ops.set(style, "width", "20%")
local nextStyle = check(style)
assert(nextStyle.declarations[1] == first.declarations[1])
assert(nextStyle.declarations[2] ~= first.declarations[2])
ops.remove(style, "transform")
ops.define(style, "transform", "translateX(50%) rotate(45deg)")
assert(check(style).declarations[3] == first.declarations[1])
for _, width in {false, "", "0", 0, -0.0, "40%", 42, "40px", " 40px ", "calc(100% - 4px)", string.rep(" ",520).."1px"} do
	ops.set(style, "width", width)
	check(style)
end
for i=1,136 do check({["--var"..i] = "a"}) end
check(style)
local calls = 0
local getter = ops.functionSlots(function() calls += 1 return calls.."px" end, "get width", 0, "method")
ops.defineAccessor(style,"width",getter,nil,true,true)
assert(read(style).declarations[1].value == "1px")
assert(read(style).declarations[1].value == "2px" and calls == 2)
local external = html.normalizeStyle({width = "10px"})
local copied = snapshots.fromStyle(external)
external.entries[1].declaration.tokens[1].value = "9"
assert(copied.declarations[1].tokens[1].value == "10")
assert(snapshots.fromStyle(external).declarations[1].tokens[1].value == "9")
external.entries[1].declaration.tokens[1].kind = false
assert(not pcall(snapshots.fromStyle, external))
return {cases = cases}
