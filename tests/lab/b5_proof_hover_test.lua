-- Tests for lab/WuberLab/ProofHover.lua:
--   1. Runs a_proof_hover_raised and a_proof_hover_owncolour in the fake game through L.AutoStart.
--   2. Verifies both pass, nothing is sent, no Lua errors, and state is put back.
--   3. Proves each check catches the regression when the fix in Wuber/ is undone (mutants killed).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local PROOF_HOVER = LAB_DIR .. "/ProofHover.lua"
if not H.exists(PROOF_HOVER) then
	test("b5 proof hover: ProofHover.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local SCREENS = { "a_proof_hover_raised", "a_proof_hover_owncolour" }

local function runAuto(rewrite)
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080, rewrite = rewrite })
	settle(w)
	local L, W = c.ns.WuberLab, c.W
	local chunk = assert(loadfile(PROOF_HOVER))
	setfenv(chunk, c.env)
	chunk("WuberLab", L)

	c.env.IsInGuild = function() return true end
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	W.UI.Toggle(true)
	w:advance(2)

	local beforeSent = c.sent or 0
	local beforeWhispers = #(w.whispers or {})
	local beforeAdvanced = W.db and W.db.advanced
	local started, why = L.AutoStart({ words = SCREENS })
	ok(started, "AutoStart succeeded: " .. tostring(why))
	for _ = 1, 3000 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	ok(not L.AutoRunning(), "Auto check finished")
	return L.lastAuto or {}, c, w, beforeSent, beforeWhispers, beforeAdvanced
end

local function screenSeen(last, id)
	for _, s in ipairs(last.screens or {}) do
		if s.id == id then return true end
	end
	return false
end

local function verifyRows(last, id)
	local out = {}
	for _, r in ipairs(last.results or {}) do
		if r.id == id and type(r.kind) == "string" and r.kind:find("^verify") then
			out[#out + 1] = r
		end
	end
	return out
end

test("b5 proof hover: both hover checks pass in the fake game, send nothing, and restore state", function()
	local last, c, w, beforeSent, beforeWhispers, beforeAdvanced = runAuto()
	eq(last.reason, nil, "Auto check ended cleanly")

	ok(screenSeen(last, "a_proof_hover_raised"), "a_proof_hover_raised ran")
	ok(screenSeen(last, "a_proof_hover_owncolour"), "a_proof_hover_owncolour ran")

	local r1 = verifyRows(last, "a_proof_hover_raised")
	for _, r in ipairs(r1) do
		eq(r.status, "pass", r.kind .. ": " .. tostring(r.detail))
	end

	local r2 = verifyRows(last, "a_proof_hover_owncolour")
	for _, r in ipairs(r2) do
		eq(r.status, "pass", r.kind .. ": " .. tostring(r.detail))
	end

	eq(c.W.db.advanced, beforeAdvanced, "W.db.advanced restored")
	eq(c.sent or 0, beforeSent, "no addon messages sent")
	eq(#(w.whispers or {}), beforeWhispers, "no whispers sent")
	eq(#(w.errors or {}), 0, "no Lua errors: " .. table.concat(w.errors or {}, "; "))
	clean(w)
end)

test("b5 proof hover: a_proof_hover_raised says look when OnLeave sets card fill instead of raised", function()
	local find = 'T.Tip(st.controls["drive.bell"].edit, W.L["Alert character"], bellTip)' -- (a line of the page's build)
	local hit = false
	local function rewrite(addon, f, text)
		if addon ~= "Wuber" or not f:gsub("\\", "/"):find("UI/Settings/Pages.lua", 1, true) then return text end
		local s, e = text:find(find, 1, true)
		if not s then error("target line not found in Pages.lua") end
		hit = true
		return text:sub(1, e) .. ' st.controls["drive.bellTest"]:HookScript("OnLeave", function(self) self.fill:SetColor("card") end)' .. text:sub(e + 1)
	end
	local last, _, w = runAuto(rewrite)
	ok(hit, "mutant applied to Pages.lua")
	local r1 = verifyRows(last, "a_proof_hover_raised")
	local anyLook = false
	local diag = {}
	for _, r in ipairs(r1) do
		diag[#diag + 1] = tostring(r.kind) .. "=" .. tostring(r.status) .. "(" .. tostring(r.detail) .. ")"
		if r.status == "look" then anyLook = true end
	end
	ok(anyLook, "a_proof_hover_raised caught the mutant; reason=" .. tostring(last.reason) .. " rows=" .. table.concat(diag, " | "))
	clean(w)
end)

-- (3.0.0: that pill has its style's own red now, so the colour a screen gives a pill itself is looked at here)
test("b5 proof hover: a colour that a screen gave a pill's words outlives the mouse over it", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, {})
	w:advance(5)
	local Th, env = c.W.Theme, c.env
	local b = Th.Pill(env.UIParent, "Hide", "dark", 120, 34)
	b:SetPoint("CENTER")
	b:Show()
	b.label:SetTextColor(Th.RGB("red"))
	local function words() local r, g, bl = b.label:GetTextColor() return ("%.2f %.2f %.2f"):format(r, g, bl) end
	local red = ("%.2f %.2f %.2f"):format(Th.RGB("red"))
	eq(words(), red, "at rest")
	b:GetScript("OnEnter")(b)
	eq(words(), red, "under the mouse")
	b:GetScript("OnLeave")(b)
	eq(words(), red, "after it")
	clean(w)
end)

-- (3.0.0: the pill's red is the look's own for what takes something away, no colour the menu sets)
test("b5 proof hover: a_proof_hover_owncolour says look when a hover paints the red words white", function()
	local find = "b.label:SetTextColor(T.RGB(st.text))"
	local hit = false
	local function rewrite(addon, f, text)
		if addon ~= "Wuber" or not f:gsub("\\", "/"):find("Theme/Widgets.lua", 1, true) then return text end
		local s, e = text:find(find, 1, true)
		if not s then error("target line not found in Widgets.lua") end
		hit = true
		return text:sub(1, s - 1) .. "b.label:SetTextColor(T.RGB(b.hover and \"white\" or st.text))" .. text:sub(e + 1)
	end
	local last, _, w = runAuto(rewrite)
	ok(hit, "mutant applied to Widgets.lua")
	local r2 = verifyRows(last, "a_proof_hover_owncolour")
	eq(#r2, 1, "1 result for a_proof_hover_owncolour")
	eq(r2[1].status, "look", "a_proof_hover_owncolour caught the mutant: " .. tostring(r2[1].detail))
	clean(w)
end)
