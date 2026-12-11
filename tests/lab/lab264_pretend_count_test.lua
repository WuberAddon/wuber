-- Tests for 2.6.4 step 00b: Lab pretend confirmed summons count (/lab pioneer <n> | stop, Tools button).
-- Checks: on, off, and gone after a reload, both ways; WuberDB untouched; logout marker skips pretend data.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/WuberLab.toc") then
	test("lab pretend count: WuberLab not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function makeClient(saved)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", {
		spot = "Orgrimmar",
		class = "WARLOCK",
		level = 60,
		money = 100000,
		faction = "Horde",
		addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI,
		saved = saved,
	})
	settle(w)
	return w, c, c.ns.WuberLab
end

local function findToolButton(panel, startsWith)
	if not panel or type(panel.GetChildren) ~= "function" then return nil end
	local queue = { panel }
	while #queue > 0 do
		local f = table.remove(queue, 1)
		if (not f.GetObjectType or f:GetObjectType() == "Button") and type(f.GetText) == "function" then
			local txt = f:GetText()
			if type(txt) == "string" and txt:sub(1, #startsWith) == startsWith then return f end
		end
		if type(f.GetChildren) == "function" then
			for _, ch in ipairs({ f:GetChildren() }) do queue[#queue + 1] = ch end
		end
	end
	return nil
end

test("lab pretend count: /lab pioneer <n> and stop work without touching WuberDB and vanish on reload", function()
	local w, c, L = makeClient()
	local W = c.W
	local DR = W.Drive
	eq(DR.RankInfo().n, 0, "starts at 0")

	local chat = {}
	local origSay = c.env.DEFAULT_CHAT_FRAME and c.env.DEFAULT_CHAT_FRAME.AddMessage
	if c.env.DEFAULT_CHAT_FRAME then
		c.env.DEFAULT_CHAT_FRAME.AddMessage = function(self, msg)
			chat[#chat + 1] = tostring(msg)
			if origSay then origSay(self, msg) end
		end
	end

	c.env.SlashCmdList.WUBERLAB("pioneer 417")
	local info = DR.RankInfo()
	eq(info.n, 417, "RankInfo reports 417")
	local rung, title, nextAt = W.RankOf(417)
	eq(info.rung, rung, "rung matches W.RankOf(417)")
	eq(info.title, title, "title matches W.RankOf(417)")
	eq(info.nextAt, nextAt, "nextAt matches W.RankOf(417)")
	eq(info.toNext, nextAt - 417, "toNext matches 417")
	eq(DR.RankCount(), 0, "RankCount in WuberDB is still 0")
	eq(W.Char().rank, nil, "WuberDB char rank untouched")

	local said = table.concat(chat, "\n")
	ok(said:find("pretend confirmed summons 417", 1, true), "chat announces 417: " .. said)
	ok(said:find("this window only", 1, true), "chat says this window only: " .. said)

	c.env.SlashCmdList.WUBERLAB("pioneer 420")
	eq(DR.RankInfo().n, 420, "RankInfo updates to 420")

	-- Logout marker must not save pretend data while active
	local mark = L.RestartMark()
	ok(mark, "logout marker created")
	eq(mark.wuber, nil, "logout marker skips WuberDB fingerprint while pretend count is active")

	-- Stop restores real count
	c.env.SlashCmdList.WUBERLAB("pioneer stop")
	eq(DR.RankInfo().n, 0, "stop restores real count 0")
	eq(L.pretendCount, nil, "pretendCount cleared on stop")

	-- Turn back on and simulate /reload: must be gone after reload
	c.env.SlashCmdList.WUBERLAB("pioneer 419")
	eq(DR.RankInfo().n, 419, "RankInfo reports 419 before reload")
	local saved = { WuberDB = c.env.WuberDB, WuberLabDB = c.env.WuberLabDB }
	clean(w)

	local w2, c2, L2 = makeClient(saved)
	eq(L2.pretendCount, nil, "pretendCount is nil after reload")
	eq(c2.W.Drive.RankInfo().n, 0, "RankInfo is 0 after reload")
	clean(w2)
end)

test("lab pretend count: Tools button toggles on, off, and is gone after reload", function()
	local w, c, L = makeClient()
	local DR = c.W.Drive
	c.env.SlashCmdList.WUBERLAB("show")
	w:advance(0.1)

	local toolsTab = findToolButton(L.panel and L.panel.frame, "Tools")
	if toolsTab then
		c:clickOn(toolsTab)
	else
		L.panel.tab = "Tools"
		L.RefreshPanel()
	end
	w:advance(0.1)

	local btn = L.panel and L.panel.toolButtons and L.panel.toolButtons.pioneer
	ok(btn, "Pretend confirmed summons button found in Tools")
	c:clickOn(btn)
	w:advance(0.1)

	eq(DR.RankInfo().n, 417, "Tools button sets pretend count to 417")
	eq(c.W.Char().rank, nil, "WuberDB untouched by Tools button")
	local label = btn.label and btn.label:GetText() or ""
	ok(label:find("417", 1, true), "button label shows 417 when active: " .. tostring(label))

	c:clickOn(btn)
	w:advance(0.1)
	eq(DR.RankInfo().n, 0, "second click turns pretend count off")
	eq(L.pretendCount, nil, "pretendCount is nil after toggle off")

	-- Turn on via button and simulate /reload
	c:clickOn(btn)
	w:advance(0.1)
	eq(DR.RankInfo().n, 417, "button turns it back on before reload")
	local saved = { WuberDB = c.env.WuberDB, WuberLabDB = c.env.WuberLabDB }
	clean(w)

	local w2, c2, L2 = makeClient(saved)
	eq(L2.pretendCount, nil, "pretendCount is nil after reload (button)")
	eq(c2.W.Drive.RankInfo().n, 0, "RankInfo is 0 after reload (button)")
	clean(w2)
end)
