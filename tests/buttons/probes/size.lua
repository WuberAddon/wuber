-- tests/buttons/probes/size.lua: one probe row per control of the size card (UI.Coach, 2.9.0) on its two scenes, size_card
-- (a rider) and size_card_drive (a Warlock: the driving window's Small / Medium / Large under the window's; both rows of
-- buttons come from the same line, so one row per label covers both and its check takes either). Runner:
-- tests/buttons/size_probes_test.lua.
local function ok(cond, msg)
	if not cond then error(msg or "probe assertion failed", 2) end
end
local function near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.001 end
local function card(ctx) return ctx.W.UI.SizeCard and ctx.W.UI.SizeCard() end
local function sizes(ctx) return ctx.W.UI.SIZES, ctx.W.UI.DRIVE_SIZES end

local rows = {}
for _, on in ipairs({ "size_card", "size_card_drive" }) do
	local drive = on == "size_card_drive"
	for _, k in ipairs({ "small", "medium", "large" }) do
		local label = k:sub(1, 1):upper() .. k:sub(2)
		rows[#rows + 1] = {
			id = label .. " <Button> @Coach.lua", on = on,
			does = drive and ("Clicking " .. label .. " sets the window, or the driving window, to " .. label .. " at once.")
				or ("Clicking " .. label .. " sets the window to " .. label .. " at once (UI.SetSize)."),
			check = function(ctx)
				local S, D = sizes(ctx)
				local db = ctx.W.db
				local win = near(db.scale, S[k])
				local dw = drive and ((k == "medium" and db.miniScale == nil) or near(db.miniScale, D[k]))
				ok(win or dw, label .. ": the saved size is " .. tostring(db.scale) .. ", the driving window's " .. tostring(db.miniScale))
				local c = card(ctx)
				ok(c and c:IsShown(), "the card stays up after a pick (Done ends it)")
			end,
		}
	end
	rows[#rows + 1] = {
		id = "Fit my screen <Button> @Coach.lua", on = on,
		does = "Clicking Fit my screen clears the saved size: the window takes the size made for the screen.",
		setup = function(ctx) ctx.W.db.scale = 1.1 end,
		check = function(ctx)
			ok(ctx.W.db.scale == nil, "no saved size after Fit my screen: " .. tostring(ctx.W.db.scale))
			ok(ctx.W.UI.SizeChoice() == "fit", "the choice reads Fit my screen")
		end,
	}
	rows[#rows + 1] = {
		id = "Done <Button> @Coach.lua", on = on,
		does = "Clicking Done closes the card for good (it never asks again).",
		check = function(ctx)
			local c = card(ctx)
			ok(not (c and c:IsShown()), "the card is gone")
			ok(ctx.W.db.sizeAsked == true, "asked for good")
		end,
	}
	rows[#rows + 1] = {
		id = "[circle] <Button> @Coach.lua", on = on,
		does = "Clicking the x closes the card for good and keeps the size as it is.",
		setup = function(ctx) ctx.size0 = ctx.W.db.scale end,
		check = function(ctx)
			local c = card(ctx)
			ok(not (c and c:IsShown()), "the card is gone")
			ok(ctx.W.db.sizeAsked == true, "asked for good")
			ok(ctx.W.db.scale == ctx.size0, "the size is kept")
		end,
	}
end
return rows
