-- Bug hunt wave 4 promises for UI.Rider.SeaRoute (Wuber/UI/Rider/SeaRoute.lua).
-- Prefix: b7searoute.
return function(Hunt)
	local function sr(ctx)
		local m = ctx:mod("UI.Rider.SeaRoute")
		if not (m and m.Split and m.Arrow and m.Draw and m.Hide) then ctx:cannot("no UI.Rider.SeaRoute") end
		return m
	end

	Hunt.promise{
		id = "b7searoute.split_separates_boat_crossing",
		area = "SeaRoute",
		text = "SeaRoute.Split separates legs before, at, and after a cross-continent boat leg.",
		source = "Wuber/UI/Rider/SeaRoute.lua:24-43",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local legs = {
				{ cont = 1, to = 1, kind = "flight", pts = { 10, 20, 40, 20 } },
				{ cont = 1, to = 2, kind = "boat", pts = { 40, 20, 120, 30 } },
				{ cont = 2, to = 2, kind = "flight", pts = { 120, 30, 160, 40 } },
			}
			local s = SR.Split(legs, 1)
			if #s.mine ~= 1 or not s.cross or #s.other ~= 1 or s.word ~= "boat" then
				ctx:fail("SeaRoute.Split did not split boat crossing legs properly.", "word=" .. tostring(s.word))
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.split_recognizes_zeppelin",
		area = "SeaRoute",
		text = "SeaRoute.Split labels a cross-continent zeppelin leg with word 'zeppelin'.",
		source = "Wuber/UI/Rider/SeaRoute.lua:30-34",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local legs = {
				{ cont = 1, to = 2, kind = "zeppelin", pts = { 20, 20, 90, 20 } },
			}
			local s = SR.Split(legs, 1)
			if s.word ~= "zeppelin" or s.cross ~= legs[1] then
				ctx:fail("SeaRoute.Split did not label zeppelin crossing.", "word=" .. tostring(s.word))
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.split_ignores_same_continent_boat",
		area = "SeaRoute",
		text = "SeaRoute.Split does not treat a same-continent boat leg as a crossing.",
		source = "Wuber/UI/Rider/SeaRoute.lua:30",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local legs = {
				{ cont = 1, to = 1, kind = "boat", pts = { 10, 20, 40, 20 } },
			}
			local s = SR.Split(legs, 1)
			if s.cross ~= nil or #s.mine ~= 1 then
				ctx:fail("SeaRoute.Split treated a same-continent boat as a crossing.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.split_handles_nil_or_empty",
		area = "SeaRoute",
		text = "SeaRoute.Split safely returns empty mine/other and nil cross for nil or empty legs.",
		source = "Wuber/UI/Rider/SeaRoute.lua:24-26",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local s = SR.Split(nil, 1)
			if #s.mine ~= 0 or #s.other ~= 0 or s.cross ~= nil or s.word ~= nil then
				ctx:fail("SeaRoute.Split(nil) did not return an empty split.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.arrow_builds_label_and_direction",
		area = "SeaRoute",
		text = "SeaRoute.Arrow builds a spec with label 'continues by <kind>' pointing toward the cut edge.",
		source = "Wuber/UI/Rider/SeaRoute.lua:56-71",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local s = SR.Split({
				{ cont = 1, to = 1, kind = "flight", pts = { 10, 20, 50, 40 } },
				{ cont = 1, to = 2, kind = "zeppelin", pts = { 50, 40, 140, 40 } },
			}, 1)
			local a = SR.Arrow(s, 100)
			if not (a and a.label == "continues by zeppelin" and a.dir == 1 and a.x1 == 50 and a.x2 == 100) then
				ctx:fail("SeaRoute.Arrow did not produce expected label and coordinates.", tostring(a and a.label))
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.arrow_enforces_min_gap",
		area = "SeaRoute",
		text = "When the cut edge is closer than SeaRoute.GAP, Arrow extends the arrow to at least GAP pixels.",
		source = "Wuber/UI/Rider/SeaRoute.lua:20,67",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local s = SR.Split({
				{ cont = 1, to = 2, kind = "boat", pts = { 50, 40, 120, 40 } },
			}, 1)
			local a = SR.Arrow(s, 52)
			if not (a and math.abs(a.x2 - a.x1) >= SR.GAP) then
				ctx:fail("SeaRoute.Arrow did not enforce minimum GAP length.", "len=" .. tostring(a and math.abs(a.x2 - a.x1)))
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.arrow_returns_nil_without_crossing",
		area = "SeaRoute",
		text = "SeaRoute.Arrow returns nil when there is no crossing or the edge is invalid.",
		source = "Wuber/UI/Rider/SeaRoute.lua:57-59",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local s = SR.Split({ { cont = 1, to = 1, kind = "flight", pts = { 10, 20, 40, 20 } } }, 1)
			if SR.Arrow(s, 100) ~= nil then
				ctx:fail("SeaRoute.Arrow returned non-nil when no crossing existed.", "")
			end
			local s2 = SR.Split({ { cont = 1, to = 2, kind = "boat", pts = { 10, 20, 80, 20 } } }, 1)
			if SR.Arrow(s2, nil) ~= nil then
				ctx:fail("SeaRoute.Arrow returned non-nil for nil edge.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.draw_creates_visible_pieces",
		area = "SeaRoute",
		text = "SeaRoute.Draw creates and shows the line, arrowheads, and label on the parent frame.",
		source = "Wuber/UI/Rider/SeaRoute.lua:94-135",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local env = ctx.me.env
			local parent = env.CreateFrame("Frame", nil, env.UIParent)
			parent:SetSize(200, 120)
			parent:Show()
			local s = SR.Split({ { cont = 1, to = 2, kind = "boat", pts = { 20, 40, 100, 40 } } }, 1)
			local spec = SR.Arrow(s, 80)
			local drawn = SR.Draw(parent, spec)
			if not (drawn and drawn.line and drawn.label and drawn.label:GetText() == "continues by boat") then
				ctx:fail("SeaRoute.Draw did not create the arrow line and label.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.hide_hides_drawn_pieces",
		area = "SeaRoute",
		text = "SeaRoute.Hide hides the home frame, line, arrowheads, and label of a drawn arrow.",
		source = "Wuber/UI/Rider/SeaRoute.lua:87-92",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local env = ctx.me.env
			local parent = env.CreateFrame("Frame", nil, env.UIParent)
			parent:SetSize(200, 120)
			parent:Show()
			local s = SR.Split({ { cont = 1, to = 2, kind = "boat", pts = { 20, 40, 100, 40 } } }, 1)
			local drawn = SR.Draw(parent, SR.Arrow(s, 80))
			SR.Hide(drawn)
			if (drawn.home and drawn.home:IsVisible()) or (drawn.line and drawn.line:IsVisible()) or (drawn.label and drawn.label:IsVisible()) then
				ctx:fail("SeaRoute.Hide left pieces of the arrow shown.", "")
			end
		end,
	}

	Hunt.promise{
		id = "b7searoute.draw_reuses_existing_table",
		area = "SeaRoute",
		text = "Passing an earlier Draw result as reuse updates it in place instead of creating a new home frame.",
		source = "Wuber/UI/Rider/SeaRoute.lua:86,94-105",
		kind = "scenario",
		check = function(ctx)
			local SR = sr(ctx)
			local env = ctx.me.env
			local parent = env.CreateFrame("Frame", nil, env.UIParent)
			parent:SetSize(200, 120)
			parent:Show()
			local s1 = SR.Split({ { cont = 1, to = 2, kind = "boat", pts = { 20, 40, 100, 40 } } }, 1)
			local d1 = SR.Draw(parent, SR.Arrow(s1, 80))
			local s2 = SR.Split({ { cont = 1, to = 2, kind = "zeppelin", pts = { 20, 60, 110, 60 } } }, 1)
			local d2 = SR.Draw(parent, SR.Arrow(s2, 90), nil, d1)
			if not (d2 and d2.home == d1.home and d2.label:GetText() == "continues by zeppelin") then
				ctx:fail("SeaRoute.Draw did not reuse the existing arrow frame and update its label.", "")
			end
		end,
	}
end
