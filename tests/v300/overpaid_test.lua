-- A rider who pays more than the fare has paid: on both sides, at once, and nobody is reminded, thanked twice or asked for more, with the
-- pay reminders on and off, and whether the rider has Wuber or not.
-- lua5.1 tests/run.lua --files=v300/overpaid_test
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local FARE, GAVE = 16900, 20000

for _, wuber in ipairs({ true, false }) do
	for _, remind in ipairs({ true, false }) do
		test(("v300 overpaid: 1g69s asked, 2g given, reminders %s, the rider %s Wuber: paid, and no reminder"):format(remind and "on" or "off",
			wuber and "with" or "without"), function()
			local w = T.newWorld({ tradeOrder = "real" })
			local d = P.driver(w, nil, { price = FARE })
			local r = wuber and P.rider(w) or nil
			local bot = not wuber and w:addBot(P.RIDER, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
			T.settle(w)
			P.open(w, d)
			d.W.Drive.SetOpt("remindPay", remind)
			eq(d.W.Drive.opts().remindPay ~= false, remind, "control: the setting")
			if r then
				P.knows(w, r, P.DRIVER)
				r.W.db.tipPct = 0
				P.request(w, r, P.DRIVER)
				P.reach(w, r, "ingroup")
			else
				w:botWhisper(P.RIDER, d, "summon to Ratchet pls")
				P.wait(w, 30, "the rider is in the group", function() return bot.group end)
			end
			P.cast(w, d, P.RIDER)
			P.portal(w, P.CLICK1, P.CLICK2)
			if r then P.takeSummon(w, r) end
			P.wait(w, 20, "the rider has landed", function() return P.rowState(d, P.RIDER) == "arrived" end)
			eq(P.row(d, P.RIDER).price, FARE, "control: the fare")
			local row, had = P.row(d, P.RIDER), d.player.money
			P.pay(w, d, r or { player = bot }, GAVE)
			eq(d.player.money - had, GAVE, "control: the driver has the gold")
			eq(row.paid, GAVE, "the driver's list has all of it")
			eq(d.W.Drive.Due(row), 0, "nothing is due")
			ok(row.state == "paid" or row.state == "done", "paid: " .. tostring(row.state))
			if r then
				eq(r.W.ride and r.W.ride.state, "done", "the rider's ride is over")
				eq(r.W.ride.paidSoFar or r.W.ride.paid, GAVE, "with what they gave")
				ok(not r.W.ride.unpaid, "and it is not unpaid")
			end
			-- four minutes, the driver clicks whatever the button offers
			local from = #w.whispers
			for _ = 1, 48 do
				if d.env.WuberDriveButton:IsShown() then P.press(d) end
				w:advance(5)
			end
			local thanks = 0
			for i = from + 1, #w.whispers do
				local x = w.whispers[i]
				if x.to == P.RIDER and x.how ~= "addon" then
					local text = tostring(x.text)
					ok(not text:find("trade", 1, true) and not text:find("mail", 1, true) and not text:find("due", 1, true), "asked to pay after paying: " .. text)
					thanks = thanks + 1
				end
			end
			ok(thanks <= 1, "at most one thank-you, not " .. thanks)
			eq(d.W.Drive.BlockEntry(P.key(P.RIDER)), nil, "nobody who paid is blocked")
			eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
			T.clean(w)
		end)
	end
end
