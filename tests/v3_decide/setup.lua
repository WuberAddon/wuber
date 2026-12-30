-- Shared by the tests of "You Drive, You Decide" and the WUBER HOUR pop-up (version 3). Not a test file.
-- local C = assert(loadfile(T.dir .. "/v3_decide/setup.lua"))(T)
local T = ...
local C = {}

-- the rows of the page and, for each: the values of its answers, today's default first, and the options an answer sets
C.ROWS = {
	{ id = "reply", values = { true, false }, set = function(v) return { autoReply = v } end },
	{ id = "invite", values = { true, false }, set = function(v) return { autoInvite = v } end },
	{ id = "price", values = { true, false }, set = function(v) return { skipLowOffers = v } end },
	{ id = "leavers", values = { "quiet", "tell", "off" }, set = function(v)
		if v == "off" then return { autoBlock = false } end
		return { autoBlock = true, tellBlocked = v == "tell" }
	end },
	{ id = "clickers-none", values = { false, true }, set = function(v) return { clickersOffline = v } end },
}

-- a Warlock driver who has never seen the setup. o: char (more saved fields), screen = { width, height }
function C.driver(o)
	o = o or {}
	local w = T.newWorld()
	local char = { captain = "", wizard = true, frontDoor = true }
	for k, v in pairs(o.char or {}) do char[k] = v end
	local opts = { spot = "Undercity", class = "WARLOCK", youDecide = true, saved = { Wuber = { chars = { [T.ANITA:lower()] = char } } } }
	if o.screen then opts.screenW, opts.screenH = o.screen[1], o.screen[2] end
	local a = w:addClient(T.ANITA, opts)
	T.settle(w)
	local W = a.W
	W.db.coach = true
	return { w = w, a = a, W = W, DR = W.Drive, D = W.Driver, Mod = W.Mod("UI.Driver.Decide") }
end

-- realm time h:m on day n (0: the first)
function C.clock(p, h, m, n)
	local srv = 1797783600 + ((h * 60 + m) - 980) * 60 + (n or 0) * 86400
	p.a.env.GetGameTime = function() return h, m end
	p.a.env.GetServerTime = function() return srv end
end

-- what a click on this answer of this row (of Mod.Data), or on the button, does
function C.answer(p, row, a) return p.Mod.Acts[row.act]({ row = row.id, value = a.value }) end
function C.press(p, offer) return p.Mod.Acts[offer.act](offer.arg) end
-- the row called id: of the data, or of the card
function C.row(rows, id)
	for _, r in ipairs(rows) do if r.id == id then return r end end
end

function C.dump(v, seen)
	if type(v) ~= "table" then return tostring(v) end
	seen = seen or {}
	if seen[v] then return "<again>" end
	seen[v] = true
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. C.dump(v[k], seen) end
	return "{" .. table.concat(out, ",") .. "}"
end

-- fn() with the shipped fonts' own widths, on as many lines as the words take (the harness's plain rule never wraps)
function C.realWidths(fn)
	local H = T.H
	local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = 1080 / 1082, "round", "round", 1
	TL.LF.installCaseModel()
	local went, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	TL.LF.removeCaseModel()
	if not went then error(err, 0) end
end

return C
