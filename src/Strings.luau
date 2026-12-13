--!optimize 2
--!strict

-- ECMA-262 String search over Unicode scalar strings. Native plain byte
-- search does the matching; only the zero-based UTF-16 positions are mapped.
-- No mutable cache, service, listener, string prototype or boxed value is used.
local Strings = {}

local function length(value: string): number
	assert(type(value) == "string", "String search requires primitive strings")
	local count = utf8.len(value)
	assert(count ~= nil, "String search requires valid UTF-8")
	if count == #value then
		return count
	end
	local units = 0
	for _, code in utf8.codes(value) do
		assert(code <= 0x10FFFF, "String search requires Unicode scalar values")
		assert(code < 0xD800 or code > 0xDFFF, "String search does not represent lone surrogates")
		units += if code > 0xFFFF then 2 else 1
	end
	return units
end

local function position(value: number?, fallback: number, size: number): number
	if value == nil then
		return fallback
	end
	assert(type(value) == "number", "String search position requires a number")
	if value ~= value then
		return 0
	end
	return math.clamp(if value < 0 then math.ceil(value) else math.floor(value), 0, size)
end

-- A split surrogate boundary has no byte boundary. includes can start after
-- the pair; startsWith/endsWith cannot match a nonempty scalar string there.
local function boundary(value: string, unit: number, size: number): (number, boolean)
	if size == #value then
		return unit + 1, true
	end
	local units = 0
	for byte, code in utf8.codes(value) do
		if units == unit then
			return byte, true
		end
		local width = if code > 0xFFFF then 2 else 1
		if units + width > unit then
			return byte + 4, false
		end
		units += width
	end
	return #value + 1, true
end

function Strings.startsWith(value: string, search: string, from: number?): boolean
	local size = length(value)
	length(search)
	local start, exact = boundary(value, position(from, 0, size), size)
	return search == "" or (exact and value:sub(start, start + #search - 1) == search)
end

function Strings.includes(value: string, search: string, from: number?): boolean
	local size = length(value)
	length(search)
	local start = boundary(value, position(from, 0, size), size)
	return search == "" or string.find(value, search, start, true) ~= nil
end

function Strings.lastIndexOf(value: string, search: string, from: number?): number
	local size = length(value)
	length(search)
	local limit = position(if from ~= from then nil else from, size, size)
	if search == "" then return limit end
	local lastByte, exact = boundary(value, limit, size)
	if not exact then lastByte -= 1 end
	local match = 0
	while true do
		local found = string.find(value, search, match + 1, true)
		if not found or found > lastByte then break end
		match = found
	end
	if match == 0 then return -1 end
	return if size == #value then match - 1 else length(value:sub(1, match - 1))
end

function Strings.endsWith(value: string, search: string, untilPosition: number?): boolean
	local size = length(value)
	length(search)
	local finish, exact = boundary(value, position(untilPosition, size, size), size)
	if search == "" then
		return true
	end
	local start = finish - #search
	return exact and start >= 1 and value:sub(start, finish - 1) == search
end

function Strings.slice(value: string, start: number?, finish: number?): string
	local size = length(value)
	local function clampIndex(raw: number?, fallback: number): number
		if raw == nil then
			return fallback
		end
		assert(type(raw) == "number", "String slice index requires a number")
		if raw ~= raw then
			return 0
		end
		local truncated = if raw < 0 then math.ceil(raw) else math.floor(raw)
		if truncated < 0 then
			return math.max(size + truncated, 0)
		end
		return math.min(truncated, size)
	end
	local fromUnit = clampIndex(start, 0)
	local toUnit = clampIndex(finish, size)
	if toUnit <= fromUnit then
		return ""
	end
	local startByte, startExact = boundary(value, fromUnit, size)
	local endByte, endExact = boundary(value, toUnit, size)
	assert(startExact and endExact, "String slice cannot split a surrogate pair")
	return value:sub(startByte, endByte - 1)
end

function Strings.charCodeAt(value: string, index: number?): number
	local size = length(value)
	local pos = 0
	if index ~= nil then
		assert(type(index) == "number", "String charCodeAt index requires a number")
		if index ~= index then
			pos = 0
		elseif index == math.huge or index == -math.huge then
			return 0 / 0
		else
			pos = if index < 0 then math.ceil(index) else math.floor(index)
		end
	end
	if pos < 0 or pos >= size then
		return 0 / 0
	end
	if size == #value then
		return string.byte(value, pos + 1)
	end
	local units = 0
	for _, code in utf8.codes(value) do
		if code <= 0xFFFF then
			if units == pos then
				return code
			end
			units += 1
		else
			local cp = code - 0x10000
			if units == pos then
				return 0xD800 + bit32.rshift(cp, 10)
			elseif units + 1 == pos then
				return 0xDC00 + bit32.band(cp, 0x3FF)
			end
			units += 2
		end
	end
	return 0 / 0
end

return table.freeze(Strings)
