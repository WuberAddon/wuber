-- What the old tests of Ride home call its parts, found on the page of 3.0.0 (dofile it: parts(s) -> e; s is ui.screens.home). A part
-- that is not there now is a hidden frame, so a test can ask whether it shows.
local H = ...
return function(env)
	local none = env.CreateFrame("Frame", nil, env.UIParent)
	none:Hide()
	local FIND = {
		page = function(s) return s.parts.empty end,                                                 -- nobody is listed
		title = function(s) return s.parts.empty and s.parts.empty.title end,
		line = function(s) return s.parts.empty and s.parts.empty.line end,
		own = function(s) return s.parts.empty and s.parts.empty.own end,
		watch = function(s) return s.main.mode == "tell" and s.main or nil end,                       -- the one gold button
		more = function(s) return s.parts.more and s.parts.more.link end,
		wanted = function(s) return s.parts.recruit end,
		seenBlock = function(s) return s.parts.seen end,
		bounty = function(s) -- (UI.Rider.Confirm's block "ask"; its button lies in the page's foot)
			local function find(frame, is)
				for _, kid in ipairs({ frame:GetChildren() }) do
					local f = is(kid) and kid or find(kid, is)
					if f then return f end
				end
			end
			local c = find(s.column.body, function(f) return f.picks and f.box and f.towns end)
			if c then c.pin = find(s.column.foot, function(f) return f.label and f:IsShown() and (f.label:GetText() or ""):find("^Ask for a summon") end) or none end
			return c
		end,
	}
	local ROWS = { bountyGo = "pin", ping = "ping", why = "why" } -- what More opens
	return function(s)
		return setmetatable({}, { __index = function(_, k)
			if FIND[k] then return FIND[k](s) or none end
			if ROWS[k] then return s.parts.more and s.parts.more.list:Row(ROWS[k]) or none end
			error("tests/v3_home/parts.lua has no part called " .. tostring(k), 2)
		end })
	end
end
