-- 20261219-080615-H-Wuber-Net-RingTrust-lua
local T = ...
local test, eq = T.test, T.eq

test("pitrickle toldRow keeps nTold accurate when an expired key triggers pruneTold", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local clock = { t = 5000 }
	c.env.GetTime = function() return clock.t end

	local TR = c.W.Mod("Net.RingTrust")
	local K = TR.K
	TR.reset()

	-- Fill S.told to K.TOLD_MAX across enough senders to stay under TOLD_PER_SENDER.
	local idx = 0
	for s = 1, math.ceil(K.TOLD_MAX / K.TOLD_PER_SENDER) do
		local sender = "sender " .. s
		for _ = 1, K.TOLD_PER_SENDER do
			if idx >= K.TOLD_MAX then break end
			idx = idx + 1
			eq(TR.toldRow(sender, { key = "told " .. idx, name = "Told " .. idx }, 1), true, "initial row " .. idx)
		end
	end
	eq(TR.stats().told, K.TOLD_MAX, "table is full at TOLD_MAX")

	-- Expire all entries, then re-add an already-present expired key so pruneTold(t) removes it.
	clock.t = clock.t + K.TOLD_LIFE
	eq(TR.toldRow("sender 1", { key = "told 1", name = "Told 1" }, 1), true, "expired key re-added after prune")
	eq(TR.stats().told, 1, "one live told row after prune and re-add")

	-- Add K.TOLD_MAX - 1 fresh rows to fill the table back to K.TOLD_MAX.
	local fresh = 0
	for s = 1, math.ceil(K.TOLD_MAX / K.TOLD_PER_SENDER) do
		local sender = "fresh " .. s
		for _ = 1, K.TOLD_PER_SENDER do
			if fresh >= K.TOLD_MAX - 1 then break end
			fresh = fresh + 1
			eq(TR.toldRow(sender, { key = "new " .. fresh, name = "New " .. fresh }, 1), true, "fresh row " .. fresh)
		end
	end
	eq(TR.stats().told, K.TOLD_MAX, "table is full again at TOLD_MAX")

	-- One more fresh row must be refused because TOLD_MAX live rows are already held.
	eq(TR.toldRow("overflow sender", { key = "overflow 1", name = "Overflow 1" }, 1), false, "row beyond TOLD_MAX is refused")
	eq(TR.stats().told, K.TOLD_MAX, "live told count never exceeds TOLD_MAX")

	T.clean(w)
end)
