--!optimize 2
--!strict
-- A closed record builder runs through this provider on a miss. Only the
-- operations actually observed on that path can authorize reuse. Unknown
-- operations execute normally and disqualify the invocation.
local Records = require(script.Parent.Records)
local Arrays = require(script.Parent.Arrays)
local Objects = require(script.Parent.SourceObjects)
local Nulls = require(script.Parent.Nulls)

local function scalar(x: any): boolean
	local t = type(x)
	return t == "nil" or t == "number" or t == "boolean" or t == "string" or rawequal(x, Nulls.value)
end

local function copy(record: any): any
	local out = Records.adopt({}, {})
	Records.copyData(out,record)
	return out
end

-- An array can only stay opaque on a traced path. Indexing it, comparing
-- identities, passing it to arbitrary code or returning it disables reuse.
-- Its contents and identity cannot affect truthiness or a constant callback.
local function sameField(a: any,b: any): boolean
	return Objects.is(a,b) or (Arrays.owns(a) and Arrays.owns(b))
end

local function intrinsicObject(deps: any): boolean
	return type(deps)=="table" and getmetatable(deps)==nil and rawequal(rawget(deps,"Object"),Objects)
end

return function(ops: any, body: any, pure: any, ordinary: any, assign: any, mapping: any): any
	-- A module-level builder is shared by interleaved consumers. Keep a
	-- bounded working set and revalidate each invocation's own proof.
	local recent: {any} = {}
	local function valid(last: any): boolean
		for fn in last.calls do if not ordinary(fn) then return false end end
		if last.deps and not intrinsicObject(last.deps) then return false end
		if last.mapped then
			for _,entry in last.mapped.entries do
				if entry.read()~=entry.key then return false end
				if entry.data and (not ops.isPlain(entry.data) or not Records.sameData(entry.data,entry.snapshot,Objects.is)) then
					return false
				end
			end
		end
		return true
	end
	local function matches(last: any,a: any,b: any): boolean
		if not Objects.is(b,last.b) or not Records.sameData(a,last.left,sameField)
			or (last.right and not Records.sameData(b,last.right,Objects.is)) then return false end
		if last.entries then
			for _,entry in last.entries do if not valid(entry) then return false end end
			return true
		end
		return valid(last)
	end
	local function run(receiver: any, target: any, a: any, b: any, witness: any?): any
		if not ops.isPlain(a) or rawequal(a,b) or not (ops.isPlain(b) or scalar(b)) then
			return body(ops, receiver, target, a, b)
		end
		for index,last in recent do
			if matches(last,a,b) then
				if index > 1 then
					table.remove(recent,index)
					table.insert(recent,1,last)
				end
				if witness then witness.saved=last end
				return copy(last.result)
			end
		end
		local eligible, output, calls = true, nil :: any, {}
		local deps: any, mapped: any = nil, nil
		local entries: any, current: any = nil, nil
		local function remember(key: string,value: any)
			local n=current.n
			current[n+1],current[n+2],current.n=key,value,n+2
		end
		local function returned(value: any): boolean
			return mapped and mapped.outputs[value]==true or false
		end
		local function input(owner: any): boolean
			return rawequal(owner,a) or rawequal(owner,b)
		end
		local trace = setmetatable({
			untracked = function(value: any,owner: any)
				if not rawequal(value,Objects) or not intrinsicObject(owner) or (deps and deps~=owner) then
					eligible=false
				else deps=owner end
				return value
			end,
			truthy = ops.truthy,
			strictEqual = function(left: any,right: any)
				if not scalar(left) or not scalar(right) then eligible = false end
				return ops.strictEqual(left,right)
			end,
			object = function(parent: any)
				if output or parent ~= nil then eligible = false end
				output = ops.object(parent)
				return output
			end,
			readEntries = function(owner: any, predicate: any?, independent: boolean?)
				local step = ops.readEntries(owner, predicate)
				if not eligible or predicate ~= nil or not input(owner) then
					eligible = false
					return step
				end
				-- A certified loop has no reads of other input fields, loop-carried
				-- locals or early exits. Keep each iteration's own call guards and
				-- ordered writes. Replay into the fresh output in current key order.
				if independent and output and rawequal(owner,a) then
					entries={}
					local prior: any=nil
					for _,saved in recent do
						if saved.entries and Objects.is(b,saved.b) and
							(not saved.right or Records.sameData(b,saved.right,Objects.is)) then
							prior=saved.entries
							break
						end
					end
					return function()
						if current then
							current.calls,current.deps,current.mapped=calls,deps,mapped
							current=nil
						end
						while true do
							local key,value=step()
							if not key or not eligible then return key,value end
							if rawequal(value,a) then eligible=false;return key,value end
							local old=prior and prior[key]
							if old and sameField(value,old.value) and valid(old) then
								for i=1,old.n,2 do ops.set(output,old[i],old[i+1]) end
								entries[key]=old
							else
								calls,deps,mapped={},nil,nil
								current={value=value,n=0}
								entries[key]=current
								return key,value
							end
						end
					end
				end
				return function()
					local key, value = step()
					-- Same alias guard as an explicit indexed read. The key
					-- list is stable, but values must be read one at a time.
					if rawequal(value, a) then eligible = false end
					return key, value
				end
			end,
			keys = function(owner: any)
				if not input(owner) then eligible = false end
				return ops.keys(owner)
			end,
			get = function(owner: any, key: any)
				if deps and rawequal(owner,Objects) and key=="assign" then return ops.get(owner,key) end
				if not (input(owner) or scalar(owner)) or not scalar(key) then eligible = false end
				local value = ops.get(owner,key)
				-- Do not mistake a nested reference for a parameter on replay.
				if rawequal(value,a) then eligible = false end
				return value
			end,
			key = function(key: any)
				if not scalar(key) then eligible = false end
				return ops.key(key)
			end,
			set = function(owner: any,key: any,value: any)
				if not rawequal(owner,output) or type(key) ~= "string" or key == "__proto__"
					or not scalar(value) then eligible = false end
				if current and eligible then remember(key,value) end
				return ops.set(owner,key,value)
			end,
			string = function(value: any)
				-- Objects can run arbitrary coercion code, including an array
				-- whose identity was otherwise immaterial to the projection.
				if not scalar(value) then eligible = false end
				return ops.string(value)
			end,
			binary = function(operator: string,x: any,y: any)
				if (operator=="!=" or operator=="==") and Nulls.isNullish(y) and returned(x) then
					return ops.binary(operator,x,y)
				end
				if not scalar(x) or not scalar(y) then eligible = false end
				return ops.binary(operator,x,y)
			end,
			callSlots = function(fn: any,owner: any,count: number,...: any)
				if eligible and ordinary(fn) and count==select("#",...) then
					local first,second=...
					if deps and fn==assign and rawequal(owner,Objects) and count==2
						and output and rawequal(first,output) and returned(second) then
						calls[fn]=true
						if current then
							for _,name in Records.iterationKeys(second) do remember(name,rawget(second,name)) end
						end
						return ops.callSlots(fn,owner,count,...)
					end
					local read=count==1 and scalar(first) and mapping(fn)
					local key=read and read()
					if key then
						local data=ops.callSlots(fn,owner,count,...)
						if not Nulls.isNullish(data) then
							if not ops.isPlain(data) or rawequal(data,output) or input(data) then eligible=false;return data end
							for _,name in Records.ownKeys(data) do
								if type(name)~="string" or name=="__proto__" or not scalar(rawget(data,name)) then
									eligible=false;return data
								end
							end
						end
						calls[fn]=true
						mapped=mapped or {entries={},outputs={}}
						local entry: any={read=read,key=key}
						if not Nulls.isNullish(data) then
							entry.data,entry.snapshot=data,copy(data)
							mapped.outputs[data]=true
						end
						table.insert(mapped.entries,entry)
						return data
					end
				end
				if eligible and ordinary(fn) and count == select("#",...)
					and pure(fn,owner,input(owner),count,(...)) then
					calls[fn] = true
				else eligible = false end
				return ops.callSlots(fn,owner,count,...)
			end,
		}, {__index=function(_,name)
			eligible = false
			return ops[name]
		end})
		local result = body(trace,receiver,target,a,b)
		if eligible and output and rawequal(output,result) and ops.isPlain(result) then
			local saved = {b=b,left=copy(a),right=if scalar(b) then nil else copy(b),
				calls=calls,result=copy(result),deps=deps,mapped=mapped,entries=entries}
			if #recent == 8 then table.remove(recent) end
			table.insert(recent,1,saved)
			if witness then witness.saved=saved end
		end
		return result
	end
	-- A render proof must retain its own invocation's reads even if another
	-- instance evicts it from the builder's working set.
	local function observed(a: any,b: any): (any, any)
		local witness: any={}
		local result=run(nil,nil,a,b,witness)
		local last=witness.saved
		if not last then return result,nil end
		return result,function(candidate: any): boolean
			return ops.isPlain(candidate) and not rawequal(candidate,b)
				and (not last.right or ops.isPlain(b)) and matches(last,candidate,b)
		end
	end
	return function(receiver: any,target: any,a: any,b: any): any
		return run(receiver,target,a,b,nil)
	end,observed
end
