local T = ...

T.test("v292 pi FM.HomeSlot top clears st.tail when FM.State returns nil", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	local FM = W.UI.FlightMap

	local left = 2
	W.Stow = {
		IsOn = function() return left > 0 end,
		Left = function() return left end,
		Safe = function(_, fn) return true, fn() end,
		RowReason = function() return nil end,
		Today = function() return nil end,
	}

	local s = FM.State()
	T.ok(s and not s.flight and not s.reason and s.stow == 2, "precondition: Stowaways-only state")

	local content = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	T.eq(FM.HomeSlot(content, 0, 0, "top"), 0)
	T.eq(FM.HomeSlot(content, 0, 0, "under"), 0)

	-- Before TailSlot runs, Stowaways is turned off / cleared so FM.State() is now nil.
	left = 0
	T.eq(FM.State(), nil, "precondition: FM.State() is nil")

	T.eq(FM.HomeSlot(content, 0, 0, "top"), 0)
	T.eq(FM.HomeSlot(content, 0, 0, "under"), 0)
	T.eq(FM.TailSlot(content, 100, 600), 0, "TailSlot must not render stale st.tail")

	T.clean(w)
end)
