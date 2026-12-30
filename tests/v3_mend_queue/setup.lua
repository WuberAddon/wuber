-- The scene of this folder: Ana Smith drives in Undercity with two clickers beside her, riders without Wuber come from Orgrimmar.
return function(T)
	local H, eq, ok = T.H, T.eq, T.ok
	local S = { ANA = "Ana Smith", BOB = "Bob Helper", CAM = "Cam Helper", DAN = "Dan Miller", EVE = "Eve Moss", FAY = "Fay Reed", SPOT = "Undercity", FAR = "Orgrimmar" }
	function S.key(n) return (n:lower():gsub("[%s%-]+", " ")) end
	-- o.riders: who is there (Dan and Eve); o.near: these stand beside Ana; o.opts: driving settings saved before
	function S.start(o)
		o = o or {}
		local w = H.NewWorld({})
		w.helperEvents = false
		if o.loc then w:setLocale(o.loc) end
		local d = w:addClient(S.ANA, { spot = S.SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { drive = o.opts and { opts = o.opts } or nil, chars = { [S.key(S.ANA)] = { captain = "", wizard = true, crew = {
			{ name = S.BOB, role = "helper", app = false }, { name = S.CAM, role = "helper", app = false } } } } } } })
		for _, n in ipairs({ S.BOB, S.CAM }) do w:addBot(n, { spot = S.SPOT, class = "MAGE" }) end
		for _, n in ipairs(o.riders or { S.DAN, S.EVE }) do
			w:addBot(n, { spot = o.near and o.near[n] and S.SPOT or S.FAR, class = "ROGUE", acceptsInvites = true })
		end
		w:group({ S.ANA, S.BOB, S.CAM })
		w:advance(2)
		ok(d.W.Drive.SetOpen(true), "control: open")
		d.W.Drive.SetOpt("autoTrade", false)
		w:advance(4)
		d.W.UI.ShowDrive("console")
		w:advance(2)
		return w, d, d.W.Drive
	end
	function S.row(d, name) return d.W.Drive.customers[S.key(name)] end
	function S.state(d, name) local c = S.row(d, name) return c and c.state end
	function S.button(d) return d.env.WuberDriveButton end
	-- what the big button says: title, line under it
	function S.says(d)
		d.W.Drive.Button.Refresh()
		local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
		return plain(S.button(d).title:GetText()), plain(S.button(d).sub:GetText())
	end
	function S.click(d) d:clickOn(S.button(d)) end
	-- a rider the driver has in the group, far away
	function S.join(w, d, name)
		d.W.Drive.Request(name, "manual")
		w:advance(8)
		eq(S.state(d, name), "joined", "control: " .. name .. " is in the group")
	end
	-- Ana works the button and the clickers click until name has landed
	function S.bring(w, d, name)
		for _ = 1, 8 do
			local c = S.row(d, name)
			if c and c.state == "arrived" then return c end
			S.click(d)
			w:advance(1)
			w:clickPortal(S.BOB) w:clickPortal(S.CAM)
			w:advance(12)
		end
		error(name .. " never landed: " .. tostring(S.state(d, name)))
	end
	return S
end
