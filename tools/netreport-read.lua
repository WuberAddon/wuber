-- tools/netreport-read.lua: reads a pasted /wuber netreport (its first line starts "WNR1") into a table. Lua 5.1.
--   lua5.1 tools/netreport-read.lua report.txt        prints every figure, one "key = value" a line
--   loadfile("tools/netreport-read.lua")("--lib")     the functions, for tests/ui/netreport_test.lua
-- Text around the report (a chat message, code fences) is ignored.

local M = {}

local function counts(text)
	local t = {}
	for k, n in text:gmatch("([%w_]+)=([%d%.]+)") do t[k] = tonumber(n) end
	return t
end

-- "all 3/12 D 2.5/5" -> { all = { median = 3, peak = 12 }, D = ... }; "none" -> {}
local function perMinute(text)
	local t = {}
	for kind, median, peak in text:gmatch("([%a%?]+) ([%d%.e%+]+)/(%d+)") do
		t[kind] = { median = tonumber(median), peak = tonumber(peak) }
	end
	return t
end

local function versions(text)
	local t = {}
	for ver, n in text:gmatch("([%w%.]+)x(%d+)") do t[ver] = tonumber(n) end
	return t
end

local LINES = {
	["sent/min median/peak"] = { "sentPerMinute", perMinute },
	["received/min median/peak"] = { "receivedPerMinute", perMinute },
	["dropped"] = { "dropped", counts },
	["failed sends"] = { "failed", counts },
	["channel"] = { "channel", counts },
	["driver versions"] = { "versions", versions },
	["rings"] = { "rings", counts },
	["drivers heard (last hour)"] = { "heard", counts, optional = true },
	["most at once"] = { "most", tonumber, optional = true },
}

-- -> the table, or nil and why
function M.parse(text)
	text = tostring(text or ""):gsub("\r", "")
	local start = text:find("WNR1 ", 1, true)
	if not start then return nil, "no line starting WNR1" end
	local first, rest = text:sub(start):match("^([^\n]*)\n?(.*)$")
	local head = {}
	for k, v in first:gmatch("([%a_]+)=(%S+)") do head[k] = v end
	for _, k in ipairs({ "v", "type", "min", "sent", "received", "bounces", "chan", "first_driver", "drivers" }) do
		if not head[k] then return nil, "the first line has no " .. k .. " (cut off?)" end
	end
	local chan, notice = head.chan:match("^([^:]+):?(.*)$")
	local out = {
		version = head.v, realmType = head.type, minutes = tonumber(head.min), sent = tonumber(head.sent),
		received = tonumber(head.received), bouncesPerMinute = tonumber((head.bounces:match("^[%d%.]+"))),
		chan = chan, notice = notice ~= "" and notice or nil,
		firstDriverSeconds = tonumber((head.first_driver:match("^(%d+)s$"))), drivers = tonumber(head.drivers),
	}
	for line in rest:gmatch("[^\n]+") do
		local label, value = line:match("^([^:]+): (.*)$")
		local spec = label and LINES[label]
		if spec then out[spec[1]] = spec[2](value) end
		-- (3.0.0) "name 1: in=412s sent=12 back=11 ..." and "name 1 silence: n=2 ago=130s ...": as written, but for whole numbers
		local place, silence = (label or ""):match("^name (%d+)( ?%a*)$")
		if place then
			out.names = out.names or {}
			local n = out.names[tonumber(place)] or {}
			out.names[tonumber(place)] = n
			if silence ~= "" then n.silence = {} n = n.silence end
			for k, v in value:gmatch("([%w_]+)=(%S+)") do n[k] = tonumber(v) or v end
		end
	end
	for label, spec in pairs(LINES) do
		if not out[spec[1]] and not spec.optional then return nil, "no \"" .. label .. "\" line (cut off?)" end
	end
	return out
end

local function dump(t, prefix, out)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, k in ipairs(keys) do
		local v = t[k]
		if type(v) == "table" then
			dump(v, prefix .. k .. ".", out)
		else
			out[#out + 1] = prefix .. k .. " = " .. tostring(v)
		end
	end
	return out
end

if ... == "--lib" then return M end

local path = ...
local f = path and io.open(path, "rb")
if not f then
	io.stderr:write("usage: lua5.1 tools/netreport-read.lua <file with the pasted report>\n")
	os.exit(2)
end
local parsed, why = M.parse(f:read("*a"))
f:close()
if not parsed then
	io.stderr:write("netreport-read: " .. why .. "\n")
	os.exit(1)
end
print(table.concat(dump(parsed, "", {}), "\n"))
