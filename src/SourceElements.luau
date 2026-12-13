--!optimize 2
--!strict
-- Passive React-host metadata. The native element's props own this snapshot;
-- no registry roots an element through a ref callback and no binder is added.
local marker = {}
local Records = require(script.Parent.Records)
local property = "__cssSourceElement"
local SourceElements = { property = property }
function SourceElements.attach(hostProps: any, info: any)
	info.marker = marker
	hostProps[property] = info
end
function SourceElements.get(element: any): any
	if type(element) ~= "table" then
		return nil
	end
	local props = rawget(element, "props")
	local info = if type(props) == "table" then rawget(props :: any, property) else nil
	if type(info) ~= "table" or rawget(info :: any, "marker") ~= marker then return nil end
	-- The React bridge already owns its source projection. Native config
	-- metadata is only needed when this element crosses back through HTML.
	local snapshot = rawget(info :: any, "snapshot")
	if snapshot then
		local keys = {}
		for key in next, snapshot do table.insert(keys, key) end
		info.props = Records.adopt(snapshot, keys)
		info.snapshot = nil
	end
	return info
end
return table.freeze(SourceElements)
