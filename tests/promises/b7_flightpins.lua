-- Bug hunt wave 4 promises for UI.FlightPins (Wuber/UI/FlightPins.lua).
-- Prefix: b7flightpins.
return function(Hunt)
	local function fp(ctx)
		local m = ctx:mod("UI.FlightPins")
		if not (m and type(m.Pins) == "function") then ctx:cannot("no UI.FlightPins") end
		return m
	end
	local function inCombat(ctx) return ctx.me.player.combat and true or false end
	local function ui(ctx)
		local K = ctx:mod("UI.Kit")
		return K and K.ui or {}
	end
	local function onScreen(ctx) return table.concat(ctx:texts(), " | ") end

	local function openTaxi(ctx, nodes)
		ctx.w:move(ctx.name, "Thunder Bluff")
		ctx:advance(1)
		ctx.w:openTaxiMap(ctx.me, nodes or {
			{ name = "Thunder Bluff, Mulgore", type = "CURRENT" },
			{ name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 50 },
		})
		ctx:note("open the flight map at Thunder Bluff")
		ctx:advance(0.6)
	end

	local function ensureDriver(ctx, name, spot, price)
		local d = ctx.w:addClient(name, { spot = spot or "Orgrimmar", class = "WARLOCK" })
		if d.W.Char then
			d.W.Char().wizard = true
			if price then d.W.Char().price = price end
		end
		if not (d.W.Driver and d.W.Driver.SetOnline and d.W.Driver.SetOnline(true) ~= false) then
			ctx:cannot("driver could not go online")
		end
		if price and d.W.Drive and d.W.Drive.SetPrice then
			d.W.Drive.SetPrice(price)
		end
		if d.W.SendBeacon then d.W.SendBeacon() end
		ctx:advance(15)
		return d
	end

	Hunt.promise{
		id = "b7flightpins.hidden_when_map_closed",
		area = "FlightPins",
		text = "When no flight map is open, no flight map pins are active and WuberFlightPins is hidden.",
		source = "Wuber/UI/FlightPins.lua:315-336",
		kind = "scenario",
		check = function(ctx)
			local FP = fp(ctx)
			local env = ctx.me.env
			local tf = env and env.TaxiFrame
			if type(tf) == "table" and type(tf.IsShown) == "function" and tf:IsShown() == true then
				ctx:na("flight map is open")
			end
			FP.Refresh()
			if #FP.Pins() ~= 0 then
				ctx:fail("Flight pins are active even though no flight map is open.", "count=" .. #FP.Pins())
			end
			local holder = env and env.WuberFlightPins
			if holder and holder:IsShown() then
				ctx:fail("WuberFlightPins holder is shown when no flight map is open.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7flightpins.off_when_setting_disabled",
		area = "FlightPins",
		text = "When Flight offers is off in Settings, opening the flight map shows no price tags and Why explains it.",
		source = "Wuber/UI/FlightPins.lua:328-331,577-579",
		kind = "scenario",
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" end,
		check = function(ctx)
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			db.flightOffers = false
			ensureDriver(ctx, "PinDriverA", "Orgrimmar", 5000)
			openTaxi(ctx)
			if #FP.Pins() ~= 0 then
				ctx:fail("Flight pins showed even though flightOffers is false.", "count=" .. #FP.Pins())
			end
			local why = FP.Why and FP.Why() or ""
			if not why:find("off in Settings", 1, true) then
				ctx:fail("FlightPins.Why did not explain that Flight offers is off in Settings.", tostring(why))
			end
		end,
	}

	Hunt.promise{
		id = "b7flightpins.shows_tag_for_open_driver",
		area = "FlightPins",
		text = "When an open driver summons to a reachable flight point, opening the flight map shows a price tag for that point.",
		source = "Wuber/UI/FlightPins.lua:349-427,468-527",
		kind = "scenario",
		needs = { place = "town", role = "rider", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" and sit.ride == "none" end,
		check = function(ctx)
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			if db.flightOffers == false then ctx:na("flightOffers disabled") end
			ensureDriver(ctx, "PinDriverB", "Orgrimmar", 5000)
			openTaxi(ctx)
			local pins = FP.Pins()
			if #pins == 0 then
				ctx:fail("No flight pin appeared for an open driver summoning to Orgrimmar.", onScreen(ctx))
			end
			local found = false
			for _, p in ipairs(pins) do
				if p.node and p.node:find("Orgrimmar", 1, true) and p.tag and p.tag:IsShown() then
					found = true
					break
				end
			end
			if not found then
				ctx:fail("No shown price tag was placed on Orgrimmar for the open driver.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7flightpins.cheapest_driver_wins",
		area = "FlightPins",
		text = "When two open drivers summon to the same flight point at different prices, the pin shows the cheaper price.",
		source = "Wuber/UI/FlightPins.lua:350-363",
		kind = "scenario",
		needs = { place = "town", role = "rider" },
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" and sit.ride == "none" end,
		check = function(ctx)
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			if db.flightOffers == false then ctx:na("flightOffers disabled") end
			ensureDriver(ctx, "PinExpensive", "Orgrimmar", 10000)
			ensureDriver(ctx, "PinCheap", "Orgrimmar", 5000)
			local sawCheap = false
			for _, d in ipairs(ctx.W.UI.Drivers() or {}) do
				if d.state == "open" and d.price == 5000 then sawCheap = true break end
			end
			if not sawCheap then ctx:na("cheap driver price did not propagate") end
			openTaxi(ctx)
			for _, p in ipairs(FP.Pins()) do
				if p.node and p.node:find("Orgrimmar", 1, true) then
					if p.price ~= 5000 then
						ctx:fail("The flight pin did not pick the cheapest open driver for Orgrimmar.", "price=" .. tostring(p.price))
					end
					return
				end
			end
			ctx:fail("No Orgrimmar flight pin appeared when two open drivers were online.", "")
		end,
	}

	Hunt.promise{
		id = "b7flightpins.closed_driver_not_shown",
		area = "FlightPins",
		text = "A driver who goes offline no longer has a price tag on the flight map after refresh.",
		source = "Wuber/UI/FlightPins.lua:353",
		kind = "scenario",
		needs = { place = "town", role = "rider" },
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" and sit.ride == "none" end,
		check = function(ctx)
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			if db.flightOffers == false then ctx:na("flightOffers disabled") end
			local d = ensureDriver(ctx, "PinGoingOff", "Orgrimmar", 5000)
			openTaxi(ctx)
			if #FP.Pins() == 0 then ctx:na("no initial pin") end
			d.W.Driver.SetOnline(false)
			ctx:advance(15)
			FP.Refresh()
			for _, p in ipairs(FP.Pins()) do
				if p.driver == d.W.Key(d.player.name) then
					ctx:fail("An offline driver still has a flight map pin.", tostring(p.driver))
				end
			end
		end,
	}

	Hunt.promise{
		id = "b7flightpins.hides_on_taximap_closed",
		area = "FlightPins",
		text = "Closing the flight map hides all flight pins and WuberFlightPins.",
		source = "Wuber/UI/FlightPins.lua:693-696",
		kind = "scenario",
		needs = { place = "town", role = "rider" },
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" and sit.ride == "none" end,
		check = function(ctx)
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			if db.flightOffers == false then ctx:na("flightOffers disabled") end
			ensureDriver(ctx, "PinCloseMap", "Orgrimmar", 5000)
			openTaxi(ctx)
			if #FP.Pins() == 0 then ctx:na("no pin shown") end
			ctx.w:closeTaxiMap(ctx.me)
			ctx:note("close the flight map")
			ctx:advance(0.4)
			if #FP.Pins() ~= 0 then
				ctx:fail("Flight pins remained active after closing the flight map.", "count=" .. #FP.Pins())
			end
			local holder = ctx.me.env and ctx.me.env.WuberFlightPins
			if holder and holder:IsShown() then
				ctx:fail("WuberFlightPins remained shown after closing the flight map.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7flightpins.click_tag_opens_confirm",
		area = "FlightPins",
		text = "Clicking a flight pin price tag opens Wuber on that driver's Confirm view.",
		source = "Wuber/UI/FlightPins.lua:187-191,240",
		kind = "scenario",
		needs = { place = "town", role = "rider", phone = "closed" },
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" and sit.ride == "none" end,
		check = function(ctx)
			if inCombat(ctx) then ctx:na("in combat") end
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			if db.flightOffers == false then ctx:na("flightOffers disabled") end
			ensureDriver(ctx, "PinClickTag", "Orgrimmar", 5000)
			openTaxi(ctx)
			local tag
			for _, p in ipairs(FP.Pins()) do
				if p.tag and p.tag:IsShown() then tag = p.tag break end
			end
			if not tag then ctx:na("no shown tag to click") end
			ctx.me:clickOn(tag)
			ctx:note("click flight pin price tag")
			ctx:advance(1.0)
			if ui(ctx).screen ~= "confirm" then
				ctx:fail("Clicking a flight pin price tag did not open the Confirm view.", "screen=" .. tostring(ui(ctx).screen))
			end
		end,
	}

	Hunt.promise{
		id = "b7flightpins.why_explains_no_driver",
		area = "FlightPins",
		text = "When the flight map is open and no open driver summons to any node on it, FlightPins.Why explains why.",
		source = "Wuber/UI/FlightPins.lua:580-585",
		kind = "scenario",
		needs = { place = "town", role = "rider" },
		when = function(sit) return sit.combat ~= "before" and sit.ride == "none" end,
		check = function(ctx)
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			if db.flightOffers == false then ctx:na("flightOffers disabled") end
			openTaxi(ctx, {
				{ name = "Thunder Bluff, Mulgore", type = "CURRENT" },
				{ name = "Gadgetzan, Tanaris", type = "REACHABLE", cost = 80 },
			})
			if #FP.Pins() > 0 then ctx:na("a driver already matches Gadgetzan") end
			local why = FP.Why and FP.Why() or ""
			if not why:find("no open driver summons", 1, true) then
				ctx:fail("FlightPins.Why did not explain that no open driver summons to this map.", tostring(why))
			end
		end,
	}

	Hunt.promise{
		id = "b7flightpins.tag_has_tooltip",
		area = "FlightPins",
		text = "Each shown flight pin price tag carries a tooltip line naming the driver and destination.",
		source = "Wuber/UI/FlightPins.lua:171-184,506-510",
		kind = "scenario",
		needs = { place = "town", role = "rider" },
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" and sit.ride == "none" end,
		check = function(ctx)
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			if db.flightOffers == false then ctx:na("flightOffers disabled") end
			ensureDriver(ctx, "PinTipDriver", "Orgrimmar", 5000)
			openTaxi(ctx)
			for _, p in ipairs(FP.Pins()) do
				if p.node and p.node:find("Orgrimmar", 1, true) and p.tag and p.tag:IsShown() then
					local line = p.tag._tipLine or ""
					if not (line:find("summon to", 1, true) and line:find("Orgrimmar", 1, true)) then
						ctx:fail("Shown flight pin tag tooltip is missing summon destination details.", line)
					end
					return
				end
			end
			ctx:na("no shown tag")
		end,
	}

	Hunt.promise{
		id = "b7flightpins.refresh_returns_tag_count",
		area = "FlightPins",
		text = "FlightPins.Refresh returns the number of shown price tags matching the active pins with tags.",
		source = "Wuber/UI/FlightPins.lua:327,549",
		kind = "scenario",
		needs = { place = "town", role = "rider" },
		when = function(sit) return sit.combat ~= "before" and sit.net ~= "none" and sit.ride == "none" end,
		check = function(ctx)
			local FP = fp(ctx)
			local db = ctx.W.db or ctx.W.InitDB()
			if db.flightOffers == false then ctx:na("flightOffers disabled") end
			ensureDriver(ctx, "PinCountDriver", "Orgrimmar", 5000)
			openTaxi(ctx)
			local n = FP.Refresh()
			local shownTags = 0
			for _, p in ipairs(FP.Pins()) do
				if p.tag and p.tag:IsShown() then shownTags = shownTags + 1 end
			end
			if n ~= shownTags then
				ctx:fail("FlightPins.Refresh count did not match the number of shown tags.", "returned=" .. tostring(n) .. " shown=" .. shownTags)
			end
		end,
	}
end
