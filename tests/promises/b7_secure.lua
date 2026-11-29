-- Bug hunt wave 4 promises for UI.Secure (Wuber/UI/Secure.lua).
-- Prefix: b7secure.
return function(Hunt)
	local function sec(ctx)
		local m = ctx:mod("UI.Secure")
		if not m then ctx:cannot("no UI.Secure") end
		return m
	end

	Hunt.promise{
		id = "b7secure.buttons_created_and_idle_empty",
		area = "Secure",
		text = "After login, all five secure buttons exist and carry an empty macrotext when idle.",
		source = "Wuber/UI/Secure.lua:306-409",
		kind = "scenario",
		check = function(ctx)
			local env = ctx.me.env
			local names = { "WuberRequestButton", "WuberCancelButton", "WuberGoButton", "WuberAdvertButton", "WuberShareButton" }
			for _, name in ipairs(names) do
				local b = env and env[name]
				if type(b) ~= "table" then
					ctx:fail("Secure button " .. name .. " was not created.", "")
				end
				local macro = b:GetAttribute("macrotext") or ""
				if macro ~= "" then
					ctx:fail("Secure button " .. name .. " had non-empty macrotext while idle.", macro)
				end
			end
		end,
	}

	Hunt.promise{
		id = "b7secure.request_block_gone_for_unknown_driver",
		area = "Secure",
		text = "requestBlock returns 'gone' for an unknown driver key.",
		source = "Wuber/UI/Secure.lua:41-43",
		kind = "scenario",
		check = function(ctx)
			local S = sec(ctx)
			if not S.requestBlock then ctx:cannot("no requestBlock") end
			local why = S.requestBlock("unknown-driver-key-999")
			if why ~= "gone" then
				ctx:fail("requestBlock did not return 'gone' for an unknown driver.", "why=" .. tostring(why))
			end
		end,
	}

	Hunt.promise{
		id = "b7secure.request_block_self_for_own_key",
		area = "Secure",
		text = "requestBlock returns 'self' when the driver key is the player's own key.",
		source = "Wuber/UI/Secure.lua:44",
		kind = "scenario",
		check = function(ctx)
			local S = sec(ctx)
			if not S.requestBlock then ctx:cannot("no requestBlock") end
			local K = ctx:mod("UI.Kit")
			if not (K and K.rideActive and K.rideActive()) then ctx:na("no active rider ride") end
			local myKey = ctx.W.Key(ctx.name)
			if not ctx.W.drivers[myKey] then ctx:na("own key not in W.drivers") end
			local why = S.requestBlock(myKey)
			if why ~= "self" then
				ctx:fail("requestBlock did not return 'self' for own driver key.", "why=" .. tostring(why))
			end
		end,
	}

	Hunt.promise{
		id = "b7secure.request_block_paused_driver",
		area = "Secure",
		text = "requestBlock returns 'paused' when the target driver is paused.",
		source = "Wuber/UI/Secure.lua:45",
		kind = "scenario",
		check = function(ctx)
			local S = sec(ctx)
			if not S.requestBlock then ctx:cannot("no requestBlock") end
			local K = ctx:mod("UI.Kit")
			if not (K and K.rideActive and K.rideActive()) then ctx:na("no active rider ride") end
			local myKey = ctx.W.Key(ctx.name)
			for k, d in pairs(ctx.W.drivers or {}) do
				if k ~= myKey and type(d) == "table" and d.state == "paused" then
					local why = S.requestBlock(k)
					if why ~= "paused" then
						ctx:fail("requestBlock did not return 'paused' for a paused driver.", "why=" .. tostring(why))
					end
					return
				end
			end
			ctx:na("no paused driver")
		end,
	}

	Hunt.promise{
		id = "b7secure.request_block_active_during_ride",
		area = "Secure",
		text = "requestBlock returns 'active' when the player already has a ride under way.",
		source = "Wuber/UI/Secure.lua:46",
		kind = "scenario",
		when = function(sit) return sit.ride == "requested" or sit.ride == "summoning" or sit.ride == "arrived" end,
		check = function(ctx)
			local S = sec(ctx)
			if not S.requestBlock then ctx:cannot("no requestBlock") end
			local K = ctx:mod("UI.Kit")
			if not (K and K.rideActive and K.rideActive()) then ctx:na("no active rider ride") end
			local myKey = ctx.W.Key(ctx.name)
			for k, d in pairs(ctx.W.drivers or {}) do
				if k ~= myKey and type(d) == "table" and d.state == "open" then
					local why = S.requestBlock(k)
					if why ~= "active" then
						ctx:fail("requestBlock did not return 'active' during an active ride.", "why=" .. tostring(why))
					end
					return
				end
			end
			ctx:na("no other open driver")
		end,
	}

	Hunt.promise{
		id = "b7secure.request_macro_valid_whisper",
		area = "Secure",
		text = "requestMacro produces a single-line /w whisper macro within 255 bytes.",
		source = "Wuber/UI/Secure.lua:64-86",
		kind = "scenario",
		check = function(ctx)
			local S = sec(ctx)
			if not S.requestMacro then ctx:cannot("no requestMacro") end
			local myKey = ctx.W.Key(ctx.name)
			local d
			for k, v in pairs(ctx.W.drivers or {}) do
				if k ~= myKey and type(v) == "table" and v.dest and v.price then d = v break end
			end
			if not d then ctx:na("no driver in W.drivers") end
			local macro = S.requestMacro(d.key, d)
			if type(macro) ~= "string" or not macro:match("^/w %S+ .+$") or macro:find("[\r\n|]") or #macro > 255 then
				ctx:fail("requestMacro produced an invalid or oversized macro.", tostring(macro))
			end
		end,
	}

	Hunt.promise{
		id = "b7secure.block_text_has_all_reasons",
		area = "Secure",
		text = "UI.Secure BLOCK_TEXT provides a player-readable message for every block reason.",
		source = "Wuber/UI/Secure.lua:53-61",
		kind = "scenario",
		check = function(ctx)
			local S = sec(ctx)
			if type(S.BLOCK_TEXT) ~= "table" then ctx:cannot("no BLOCK_TEXT") end
			for _, k in ipairs({ "gone", "self", "paused", "active", "group", "offline", "here" }) do
				if type(S.BLOCK_TEXT[k]) ~= "string" or S.BLOCK_TEXT[k] == "" then
					ctx:fail("BLOCK_TEXT is missing a message for reason " .. k .. ".", "")
				end
			end
		end,
	}

	Hunt.promise{
		id = "b7secure.hide_overlays_clears_macrotext",
		area = "Secure",
		text = "Calling UI.Secure.hideOverlays out of combat hides all secure overlay buttons and clears their macrotext.",
		source = "Wuber/UI/Secure.lua:415",
		kind = "scenario",
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if ctx.me.player.combat then ctx:na("in combat") end
			local S = sec(ctx)
			if not S.hideOverlays then ctx:cannot("no hideOverlays") end
			S.hideOverlays()
			local env = ctx.me.env
			for _, name in ipairs({ "WuberRequestButton", "WuberCancelButton", "WuberGoButton", "WuberAdvertButton", "WuberShareButton" }) do
				local b = env and env[name]
				if b and (b:IsShown() or (b:GetAttribute("macrotext") or "") ~= "") then
					ctx:fail("hideOverlays left " .. name .. " shown or armed.", "")
				end
			end
		end,
	}

	Hunt.promise{
		id = "b7secure.request_button_clears_macro_after_click",
		area = "Secure",
		text = "After clicking WuberRequestButton out of combat, its macrotext is cleared back to empty.",
		source = "Wuber/UI/Secure.lua:290-297",
		kind = "scenario",
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if ctx.me.player.combat then ctx:na("in combat") end
			local b = ctx.me.env and ctx.me.env.WuberRequestButton
			if not b then ctx:cannot("no WuberRequestButton") end
			b:SetSize(40, 20)
			b:SetPoint("CENTER", ctx.me.env.UIParent, "CENTER", 0, 0)
			b:Show()
			ctx.me:clickOn(b)
			ctx:advance(0.1)
			b:Hide()
			if (b:GetAttribute("macrotext") or "") ~= "" then
				ctx:fail("WuberRequestButton kept a non-empty macrotext after click.", tostring(b:GetAttribute("macrotext")))
			end
		end,
	}

	Hunt.promise{
		id = "b7secure.combat_hides_open_overlays",
		area = "Secure",
		text = "Entering combat hides any shown secure overlay button and clears its macrotext.",
		source = "Wuber/UI/Secure.lua:200-230,415",
		kind = "scenario",
		when = function(sit) return sit.combat ~= "before" end,
		check = function(ctx)
			if ctx.me.player.combat then ctx:na("in combat") end
			local b = ctx.me.env and ctx.me.env.WuberShareButton
			if not b then ctx:cannot("no WuberShareButton") end
			b:SetSize(40, 20)
			b:SetPoint("CENTER", ctx.me.env.UIParent, "CENTER", 0, 0)
			b:Show()
			ctx.w:enterCombat(ctx.me)
			ctx:advance(0.2)
			if b:IsShown() or (b:GetAttribute("macrotext") or "") ~= "" then
				ctx:fail("Entering combat left WuberShareButton shown or armed.", "")
			end
		end,
	}
end
