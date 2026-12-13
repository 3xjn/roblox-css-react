--!optimize 2
--!strict
-- The exported source closure retains its own state. Both directions here
-- must be weak since a state can reach its key through a recursive callback.
local states: { [any]: any } = setmetatable({}, { __mode = "kv" }) :: any
return states
