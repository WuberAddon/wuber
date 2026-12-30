-- One row of the drivers' list by itself, for tests: dofile(T.dir .. "/v3_drivers/row.lua")(r, driver) -> row, its item, its parent.
-- driver: as the engine or a page has it; what it leaves out is filled in. on: an older row to paint again.
return function(r, driver, on, wide)
	local W = r.W
	local Cards = W.Mod("UI.Rider.Cards")
	local d = { name = "Farra Way", dest = "Ratchet", price = 5000, state = "open", team = 3, queue = 0, service = "Farra's Rides", heard = r.env.GetTime() }
	for k, v in pairs(driver or {}) do d[k] = v end
	d.key = d.key or W.Key(d.name)
	d.short, d.who = d.short or d.name:match("^%S+"), d.who or d.name
	wide = wide or 324
	local host = on and on:GetParent()
	if not host then
		local win = W.UI.state.win
		host = r.env.CreateFrame("Frame", nil, win and win:IsShown() and win or r.env.UIParent)
		host:SetSize(wide, 100)
		host:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	end
	local row = on or Cards.BuildRow(host)
	local it = Cards.RowInto({ id = d.key }, d)
	Cards.PaintRow(row, it)
	row:Fit(wide)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
	return row, it, host
end
