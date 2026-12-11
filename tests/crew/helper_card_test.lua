-- Tests for 2.6.4 step 05c: Helper's end-of-shift card (clicks + suggested share, never for Warlock).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function findBtn(c, label)
	for _, obj in ipairs(c.widgets or {}) do
		if obj.label and obj.label.GetText and obj:IsVisible() and plain(obj.label:GetText()) == label then
			return obj
		end
	end
	return nil
end

local function crewSaved(me, roles, captain)
	local crew = {}
	for n, role in pairs(roles) do
		if n ~= me then crew[#crew + 1] = { name = n, role = role, app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

local function setupCrew(beaClass, adv, extra)
	local w = H.NewWorld({})
	local roles = { [ANA] = "lock", [BEA] = (beaClass == "WARLOCK") and "lock" or "helper", [CAL] = "helper" }
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(ANA, roles, ANA) } })
	local bea = w:addClient(BEA, { spot = SPOT, class = beaClass, saved = { Wuber = crewSaved(BEA, roles, ANA) } })
	local cal = w:addClient(CAL, { spot = SPOT, class = "PRIEST", saved = { Wuber = crewSaved(CAL, roles, ANA) } })
	bea.W.db.advanced = adv
	local all = { ANA, BEA, CAL, "Dan Rider" }
	w:addBot("Dan Rider", { spot = "Orgrimmar" })
	for _, n in ipairs(extra or {}) do
		w:addBot(n, { spot = "Orgrimmar" })
		all[#all + 1] = n
	end
	w:group(all)
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(3)
	return w, ana, bea, cal
end

local function doSummonAndPay(w, ana, helper, rider, copper)
	ana.W.Drive.Do("CAST", rider)
	w:advance(1)
	if helper then helper.W.Drive.Do("HELP", rider) end
	w:advance(1)
	ana.W.Drive.Do("END", rider, 1)
	w:advance(1)
	ana.W.Drive.Do("PAID", rider, copper)
	w:advance(1)
end

test("helper_card: non-Warlock helper sees clicks and suggested share at shift end (Advanced and Simple)", function()
	for _, adv in ipairs({ true, false }) do
		local w, ana, bea = setupCrew("MAGE", adv)
		bea.W.UI.ShowDrive("console")
		w:advance(1)

		doSummonAndPay(w, ana, bea, "Dan Rider", 20000) -- 2g total -> 40% (80s) caster, 60% (1g 20s) clicker

		ana.W.Drive.SetOpen(false)
		w:advance(3)

		eq(bea.W.Driver.SheetOpen(), true, "helper shift card opens (adv=" .. tostring(adv) .. ")")
		ok(hasText(bea, "Shift complete"), "shows Shift complete")
		ok(hasText(bea, "Suggested share: 1g 20s"), "shows suggested share 1g 20s")
		ok(hasText(bea, "1 portal clicked this shift"), "shows singular portal count")
		ok(hasText(bea, "This is a suggested split, not a promise of payment."), "shows non-promise note")

		local nice = findBtn(bea, "Nice")
		ok(nice, "Nice close button is visible")
		bea:click(nice)
		w:advance(1)
		eq(bea.W.Driver.SheetOpen(), false, "Nice button closes helper shift card")
		T.clean(w)
	end
end)

test("helper_card: plural portal count and toast when helper is not on Drive tab", function()
	local w, ana, bea = setupCrew("MAGE", true, { "Eve Rider" })

	doSummonAndPay(w, ana, bea, "Dan Rider", 10000)
	doSummonAndPay(w, ana, bea, "Eve Rider", 10000)

	local toasts = {}
	local realToast = bea.W.UI.Toast
	bea.W.UI.Toast = function(text, kind, onClick)
		toasts[#toasts + 1] = { text = tostring(text), kind = kind, onClick = onClick }
		return realToast(text, kind, onClick)
	end

	-- Bea stays on Home (not Drive tab)
	ana.W.Drive.SetOpen(false)
	w:advance(3)

	eq(bea.W.Driver.SheetOpen(), false, "sheet not forced open off Drive tab")
	ok(#toasts == 1 and toasts[1].text == "Shift closed: Suggested share: 1g 20s. Click for your summary.", "toast shown off Drive tab")

	toasts[1].onClick()
	w:advance(1)
	eq(bea.W.Driver.SheetOpen(), true, "clicking toast opens helper shift card")
	ok(hasText(bea, "2 portals clicked this shift"), "shows plural portal count")
	bea.W.UI.Toast = realToast
	T.clean(w)
end)

test("helper_card: Warlock in crew never gets helper card", function()
	local w, ana, bea = setupCrew("WARLOCK", true)
	bea.W.UI.ShowDrive("console")
	w:advance(1)

	doSummonAndPay(w, ana, bea, "Dan Rider", 20000)

	ana.W.Drive.SetOpen(false)
	w:advance(3)

	eq(bea.W.Driver.SheetOpen(), false, "Warlock never gets helper shift card")
	T.clean(w)
end)

test("helper_card: helper with zero clicks and zero share gets no card", function()
	local w, ana, bea, cal = setupCrew("MAGE", true)
	bea.W.UI.ShowDrive("console")
	w:advance(1)

	-- Only Cal clicks, Bea has 0 clicks and 0 share
	doSummonAndPay(w, ana, cal, "Dan Rider", 20000)

	ana.W.Drive.SetOpen(false)
	w:advance(3)

	eq(bea.W.Driver.SheetOpen(), false, "helper with 0 clicks and 0 share gets no card")
	T.clean(w)
end)
