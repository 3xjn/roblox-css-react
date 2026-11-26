--!strict
-- Millisecond, zero-argument one-shot callbacks for source-built modules.
-- Roblox owns scheduling. The context owns only its numeric handle mapping.
local Timers = {}
export type Context = {
	setTimeout: (() -> (), number) -> number,
	clearTimeout: (number) -> (),
	setInterval: ((...any) -> (), number, ...any) -> number,
	clearInterval: (number) -> (),
	now: () -> number,
	destroy: () -> (),
}
function Timers.create(): Context
	local nextId, closed = 0, false
	local pending: { [number]: thread } = {}
	local intervals: { [number]: boolean } = {}
	local function clearTimer(id: number)
		intervals[id] = nil
		local scheduled = pending[id]
		pending[id] = nil
		if scheduled then
			task.cancel(scheduled)
		end
	end
	return {
		setTimeout = function(callback: () -> (), milliseconds: number): number
			assert(not closed, "Timer context is destroyed")
			assert(milliseconds == milliseconds and math.abs(milliseconds) < math.huge, "Timer delay must be finite")
			assert(nextId < 9007199254740991, "Timer handle range exhausted")
			nextId += 1
			local id = nextId
			pending[id] = task.delay(math.max(0, milliseconds) / 1000, function()
				if not pending[id] then
					return
				end
				-- A callback may clear/restart/destroy its owner or yield. It is no
				-- longer a pending timeout before any application code runs.
				pending[id] = nil
				callback()
			end)
			return id
		end,
		clearTimeout = clearTimer,
		setInterval = function(callback: (...any) -> (), milliseconds: number, ...: any): number
			assert(not closed, "Timer context is destroyed")
			assert(milliseconds == milliseconds and math.abs(milliseconds) < math.huge, "Timer delay must be finite")
			assert(nextId < 9007199254740991, "Timer handle range exhausted")
			nextId += 1
			local id = nextId
			local delaySeconds = math.max(0, milliseconds) / 1000
			local argc = select("#", ...)
			local args = table.pack(...)
			intervals[id] = true
			local function scheduleNext()
				if closed or not intervals[id] then
					return
				end
				pending[id] = task.delay(delaySeconds, function()
					if closed or not intervals[id] then
						return
					end
					pending[id] = nil
					scheduleNext()
					callback(table.unpack(args, 1, argc))
				end)
			end
			scheduleNext()
			return id
		end,
		clearInterval = clearTimer,
		now = function(): number
			return DateTime.now().UnixTimestampMillis
		end,
		destroy = function()
			if closed then
				return
			end
			closed = true
			for id in pending do
				clearTimer(id)
			end
			table.clear(intervals)
		end,
	}
end
return Timers
