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
export type Cache = (string, any, {StyleObjects.Entry}, Parse) -> ()

-- Each HTML factory owns a bounded set of scalar declaration inputs.
-- Always enumerate current keys and read current values in source order.
function InlineSnapshots.create(): Cache
	local recent: { [string]: {Slot} } = {}
	local names = 0
	return function(name, value, entries, parse)
		if #name > 128 or not (type(value) == "number" or type(value) == "string" and #value <= 512) then
			parse(name, value)
			return
		end
		local slots = recent[name]
		if slots then
			for _, slot in slots do
				if Objects.is(slot.value, value) then
					table.insert(entries, slot.entry)
					return
				end
			end
		end
		local before = #entries
		parse(name, value)
		if #entries == before then return end
		local entry = entries[#entries]
		if not entry.declaration then return end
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
		table.insert(slots, {value = value, entry = saved})
	end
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
