--!strict
-- Renderer-owned DOM interface identities. Native SDK inspection and source
-- values are separate views: a raw GuiObject never acquires source DOM APIs.
local SourceType = require(script.Parent.SourceType)
local Operations = require(script.Parent.SourceOperations)
local Records = require(script.Parent.Records)
local Functions = require(script.Parent.FunctionValues)
local Symbols = require(script.Parent.SourceSymbols)
local Nulls = require(script.Parent.Nulls)
local Numbers = require(script.Parent.SourceNumbers)
local Properties = require(script.Parent.Properties)
local DomClasses = {}
export type Kind = "node" | "element" | "html" | "textarea" | "form" | "br" | "text" | "document" | "fragment" | "shadow"
local identities: { [any]: Kind } = setmetatable({}, { __mode = "k" }) :: any
local prototypes: { [string]: any } = {}
export type Implementation = { read: (any, string) -> any, contains: (any, any) -> boolean }
local implementations: { [string]: Implementation } = {}
function DomClasses.registerImplementation(kind: Kind, implementation: Implementation)
	assert(not implementations[kind], "DOM kind implementation is already registered")
	implementations[kind] = implementation
end
function DomClasses.readNode(owner: any, key: string): any
	local kind = identities[owner]
	if not kind then return Operations.intrinsicError("TypeError", "Illegal Node receiver") end
	return assert(implementations[kind], "This Node kind has no native implementation").read(owner, key)
end
function DomClasses.contains(owner: any, other: any): boolean
	local kind = identities[owner]
	if not kind then return Operations.intrinsicError("TypeError", "Illegal Node receiver") end
	if other == nil or Nulls.isNull(other) then return false end
	if not identities[other] then return Operations.intrinsicError("TypeError", "contains requires a registered source Node") end
	return assert(implementations[kind], "This Node kind has no native implementation").contains(owner, other)
end
local constructorToken = {}
local function nativeElement(value: any): boolean
	return typeof(value) == "Instance" and (value :: Instance):IsA("GuiObject")
end
local function kindOf(value: any): Kind?
	return if type(value) == "table" then identities[value] else nil
end
local function isHtmlKind(actual: Kind?): boolean
	return actual == "html" or actual == "textarea" or actual == "form" or actual == "br"
end
local function member(value: any, kind: string, native: boolean): boolean
	if native and nativeElement(value) then return kind == "node" or kind == "element" or kind == "html" end
	local actual = kindOf(value)
	if kind == "node" then return actual ~= nil end
	if kind == "element" then return actual == "element" or isHtmlKind(actual) end
	if kind == "html" then return isHtmlKind(actual) end
	if kind == "fragment" then return actual == "fragment" or actual == "shadow" end
	return actual == kind
end
function DomClasses.kind(value: any): Kind? return kindOf(value) end
function DomClasses.isElement(value: any): boolean return member(value,"element",false) end
function DomClasses.prototype(kind: Kind): any
	return assert(prototypes[kind], "Unknown DOM interface kind")
end
-- Public fields cannot establish the renderer's identity. Registration is weak
-- and contains no per-owner callbacks or values that can root its key.
function DomClasses.register<T>(value: T, kind: Kind): T
	assert(type(value) == "table", "DOM identities require a renderer-owned proxy")
	local implementation = implementations[kind]
	local nodeType: any = if implementation then implementation.read(value, "nodeType") else (value :: any).nodeType
	local expected = if kind == "element" or isHtmlKind(kind) then 1 elseif kind == "text" then 3 elseif kind == "document" then 9
		elseif kind == "fragment" or kind == "shadow" then 11 else nodeType
	assert(type(nodeType) == "number" and nodeType % 1 == 0 and nodeType >= 1 and nodeType <= 12 and nodeType == expected,
		"DOM class registration disagrees with the native node kind")
	if kind == "shadow" then assert(member((value :: any).host, "element", false), "A shadow root requires a registered Element host") end
	identities[value] = kind
	return value :: T
end
local function state(owner: any): any
	local meta = if type(owner) == "table" then getmetatable(owner) else nil
	return assert(if type(meta) == "table" then rawget(meta, constructorToken) else nil, "Illegal DOM interface receiver")
end
local constructorSchema: Operations.NativeObject = {
	tag = "Function",
	hasOwn = function(owner: any, key: any): boolean return Records.hasOwn(state(owner).fields, key) end,
	get = function(owner: any, key: any, receiver: any): any return Records.readOwn(state(owner).fields, key, receiver) end,
	ownKeys = function(owner: any): any return Records.ownKeys(state(owner).fields) end,
	enumerable = function(owner: any, key: any): boolean
		local desc = Records.descriptor(state(owner).fields, key)
		return desc ~= nil and desc.enumerable
	end,
	getOwnPropertyDescriptor = function(owner: any, key: any): any return Operations.getOwnPropertyDescriptor(state(owner).fields, key) end,
	properties = function(owner: any): any return state(owner).fields end,
	prototype = function(owner: any): any
		local current = state(owner)
		local explicit, parent = Records.getPrototype(current.fields)
		return if explicit then parent else current.parent
	end,
	call = function(owner: any): never return state(owner).nativeNew() end,
	ordinaryHasInstance = function(_owner: any, value: any): boolean?
		return if typeof(value) == "Instance" then false else nil
	end,
}
local function constructor(name: string, kind: Kind, parent: any?): any
	local prototype = Operations.object(if parent then Operations.get(parent, "prototype") else nil)
	prototypes[kind] = prototype
	local fields = Operations.object()
	local owner: any = {}
	local definition: any = { fields = fields, parent = parent or Operations.getPrototype(Operations.functionValue(function() end, "", 0, "method")) }
	local function illegal(): never
		if kind == "document" or kind == "fragment" then
			error("Native capability required: detached " .. name .. " construction is not implemented", 2)
		end
		return Operations.intrinsicError("TypeError", "Illegal constructor: " .. name)
	end
	-- These SDK gateways have explicit ABIs and are excluded from source keys.
	definition.nativeNew = illegal
	definition.nativeInstanceof = function(value: any): boolean return member(value, kind, true) end
	definition.dispatch = illegal
	setmetatable(owner, { [constructorToken] = definition, __call = illegal,
		__index = function(self: any, key: any): any
			local current = state(self)
			if key == "new" then return current.nativeNew end
			if key == "instanceof" then return current.nativeInstanceof end
			return Operations.get(self, key)
		end })
	SourceType.register(owner, "function")
	Operations.defineDataProperty(fields, "name", name, false, false, true)
	Operations.defineDataProperty(fields, "length", 0, false, false, true)
	Operations.defineDataProperty(fields, "prototype", prototype, false, false, false)
	Operations.defineDataProperty(prototype, "constructor", owner, true, false, true)
	Operations.defineDataProperty(prototype, Symbols.Symbol.toStringTag, name, false, false, true)
	Records.setReceiver(fields, owner)
	Functions.callable(owner, fields, definition.dispatch)
	Operations.registerObject(owner, constructorSchema)
	-- The canonical owner anchors this lease for the module's intrinsic lifetime.
	definition.constructorLease = Operations.registerConstructor(owner, illegal)
	return owner
end
DomClasses.Node = constructor("Node", "node", nil)
DomClasses.Element = constructor("Element", "element", DomClasses.Node)
DomClasses.HTMLElement = constructor("HTMLElement", "html", DomClasses.Element)
DomClasses.HTMLTextAreaElement = constructor("HTMLTextAreaElement", "textarea", DomClasses.HTMLElement)
DomClasses.HTMLFormElement = constructor("HTMLFormElement", "form", DomClasses.HTMLElement)
DomClasses.HTMLBRElement = constructor("HTMLBRElement", "br", DomClasses.HTMLElement)
local function utf16Length(text: string): number
	local count = utf8.len(text)
	if count == nil or count == #text then
		return #text
	end
	local units = 0
	for _, code in utf8.codes(text) do
		units += if code > 0xFFFF then 2 else 1
	end
	return units
end
local function coerceTextData(value: any, treatNullishAsEmpty: boolean): string
	if value == nil then
		return if treatNullishAsEmpty then "" else "undefined"
	elseif Nulls.isNull(value) then
		return if treatNullishAsEmpty then "" else "null"
	elseif type(value) == "string" then
		return value
	elseif type(value) == "number" then
		return Numbers.toString(value)
	elseif type(value) == "boolean" then
		return tostring(value)
	end
	return tostring(value)
end
local textKeys: { [string]: boolean } = {
	nodeType = true, nodeName = true, data = true, nodeValue = true,
	textContent = true, length = true, wholeText = true, splitText = true,
}
local function createTextNode(initial: any?): any
	local backing = {
		data = if initial == nil then "" else coerceTextData(initial, false),
	}
	local function splitText(_offset: any): never
		error("Tree dependent splitText is unsupported", 2)
	end
	local node: any = setmetatable({}, {
		__has = function(_self: any, key: any): boolean
			return type(key) == "string" and textKeys[key] == true
		end,
		__index = function(_self: any, key: any): any
			if key == "nodeType" then return 3 end
			if key == "nodeName" then return "#text" end
			if key == "data" or key == "nodeValue" or key == "textContent" or key == "wholeText" then
				return backing.data
			end
			if key == "length" then return utf16Length(backing.data) end
			if key == "splitText" then return splitText end
			return nil
		end,
		__newindex = function(_self: any, key: any, value: any)
			if key == "data" then
				backing.data = coerceTextData(value, false)
			elseif key == "nodeValue" or key == "textContent" then
				backing.data = coerceTextData(value, true)
			elseif key == "nodeType" or key == "nodeName" or key == "length" or key == "wholeText" then
				error("Cannot assign to read-only Text property " .. tostring(key), 2)
			else
				error("Unsupported Text property write: " .. tostring(key), 2)
			end
		end,
	})
	Properties.register(node, function(key: any): boolean
		return type(key) == "string" and textKeys[key] == true
	end)
	return DomClasses.register(node, "text")
end
DomClasses.Text = constructor("Text", "text", DomClasses.Node)
state(DomClasses.Text).nativeNew = function(initial: any?): any
	return createTextNode(initial)
end
local DocumentFragment = constructor("DocumentFragment", "fragment", DomClasses.Node)
DomClasses.ShadowRoot = constructor("ShadowRoot", "shadow", DocumentFragment)
DomClasses.Document = constructor("Document", "document", DomClasses.Node)
for name, value in {
	DOCUMENT_POSITION_DISCONNECTED = 1, DOCUMENT_POSITION_PRECEDING = 2,
	DOCUMENT_POSITION_FOLLOWING = 4, DOCUMENT_POSITION_CONTAINS = 8,
	DOCUMENT_POSITION_CONTAINED_BY = 16, DOCUMENT_POSITION_IMPLEMENTATION_SPECIFIC = 32,
} do
	for _, owner in { DomClasses.Node, DomClasses.Element, prototypes.node, prototypes.element, prototypes.document } do
		Operations.defineDataProperty(owner, name, value, false, true, false)
	end
end
return DomClasses
