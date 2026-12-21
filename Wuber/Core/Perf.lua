-- Module: Core.Perf
-- Purpose: Off-by-default handler-timing probe (/wuber perf on|off|report) using debugprofilestop.
--   Switches itself off after 10 minutes; never saved as on across a reload.
-- API: W.Perf
-- Internals: (none)
-- Uses: Core.Runtime
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/perf/perf_probe_test.lua
-- From: new
--
local _, W = ...
local Mod = W.Module("Core.Perf", { "Core.Runtime" })

local MAX_SECS = 600
local MAX_REPORT = 600
local TOP_N = 5

local Perf = {}
W.Perf = Perf

Perf.on = false

local startedAt = 0
local stoppedAt = nil
local sessionToken = 0
local stats = {}
local totalCalls = 0

local function now()
	return type(GetTime) == "function" and tonumber(GetTime()) or 0
end

local function msNow()
	local fn = _G["debugprofilestop"]
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn)
	if ok and type(v) == "number" then return v end
	return nil
end

local function checkTimeout()
	if Perf.on and (now() - startedAt) >= MAX_SECS then
		Perf.SetOn(false)
	end
end

function Perf.IsOn()
	checkTimeout()
	return Perf.on == true
end

function Perf.SetOn(val)
	val = val == true
	if val then
		sessionToken = sessionToken + 1
		local myToken = sessionToken
		Perf.on = true
		startedAt = now()
		stoppedAt = nil
		stats = {}
		totalCalls = 0
		W.After(MAX_SECS, function()
			if Perf.on and sessionToken == myToken then
				Perf.SetOn(false)
			end
		end)
	else
		if Perf.on then stoppedAt = now() end
		Perf.on = false
		sessionToken = sessionToken + 1
	end
end

local function handlerLabel(tag, fn)
	local name = tostring(tag or "handler")
	local dbg = _G["debug"]
	if type(dbg) == "table" and type(dbg.getinfo) == "function" and type(fn) == "function" then
		local ok, info = pcall(dbg.getinfo, fn, "Sl")
		if ok and type(info) == "table" and type(info.short_src) == "string" and tonumber(info.linedefined) then
			local src = info.short_src:gsub("\\", "/")
			local rel = src:match("Wuber/(.+)$") or src:match("([^/]+)$") or "?"
			if #rel > 18 then rel = rel:match("([^/]+)$") or rel end
			return name .. " (" .. rel .. ":" .. info.linedefined .. ")"
		end
	end
	return name
end

local function finish(token, t0, tag, fn, ok, ...)
	if not Perf.on or sessionToken ~= token then return ok, ... end
	local t1 = msNow()
	if t0 and t1 then
		local dt = t1 - t0
		if dt < 0 then dt = 0 end
		local key = handlerLabel(tag, fn)
		local s = stats[key]
		if not s then
			s = { name = key, count = 0, total = 0, worst = 0 }
			stats[key] = s
		end
		s.count = s.count + 1
		s.total = s.total + dt
		if dt > s.worst then s.worst = dt end
		totalCalls = totalCalls + 1
	end
	return ok, ...
end

function Perf.Run(tag, fn, ...)
	if not Perf.IsOn() then return pcall(fn, ...) end
	local token = sessionToken
	local t0 = msNow()
	return finish(token, t0, tag, fn, pcall(fn, ...))
end

local function shortLabel(s, maxLen)
	if #s <= maxLen then return s end
	return s:sub(1, maxLen - 2) .. ".."
end

local function copySorted(list, cmp)
	local out = {}
	for i = 1, #list do out[i] = list[i] end
	table.sort(out, cmp)
	return out
end

function Perf.Report()
	checkTimeout()
	local elapsed = Perf.on and math.max(0, now() - startedAt) or (stoppedAt and math.max(0, stoppedAt - startedAt) or 0)
	local state = Perf.on and "on" or "off"
	local lines = { string.format("Perf (%.1fs, %s, %d calls):", elapsed, state, totalCalls) }
	local list = {}
	for _, s in pairs(stats) do list[#list + 1] = s end
	if #list == 0 then
		lines[#lines + 1] = "  none"
		return table.concat(lines, "\n")
	end
	local byTotal = copySorted(list, function(a, b)
		if a.total ~= b.total then return a.total > b.total end
		if a.worst ~= b.worst then return a.worst > b.worst end
		return a.name < b.name
	end)
	local byWorst = copySorted(list, function(a, b)
		if a.worst ~= b.worst then return a.worst > b.worst end
		if a.total ~= b.total then return a.total > b.total end
		return a.name < b.name
	end)
	lines[#lines + 1] = "Top total:"
	for i = 1, math.min(TOP_N, #byTotal) do
		local e = byTotal[i]
		lines[#lines + 1] = string.format("  %d. %s %.1fms (x%d)", i, shortLabel(e.name, 26), e.total, e.count)
	end
	lines[#lines + 1] = "Top worst:"
	for i = 1, math.min(TOP_N, #byWorst) do
		local e = byWorst[i]
		lines[#lines + 1] = string.format("  %d. %s %.1fms (x%d)", i, shortLabel(e.name, 26), e.worst, e.count)
	end
	local text = table.concat(lines, "\n")
	while #text > MAX_REPORT and #lines > 1 do
		table.remove(lines)
		text = table.concat(lines, "\n")
	end
	if #text > MAX_REPORT then text = text:sub(1, MAX_REPORT) end
	return text
end

function Perf.Command(arg)
	arg = tostring(arg or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	if arg == "on" then
		Perf.SetOn(true)
		W.Print("Performance probe: on (auto-off in 10 min).")
		return true
	elseif arg == "off" then
		Perf.SetOn(false)
		W.Print("Performance probe: off.")
		return false
	elseif arg == "report" then
		local rep = Perf.Report()
		for l in rep:gmatch("[^\n]+") do W.Print(l) end
		return rep
	end
	W.Print("Performance probe: " .. (Perf.IsOn() and "on" or "off") .. " (/wuber perf on|off|report).")
	return Perf.IsOn()
end
