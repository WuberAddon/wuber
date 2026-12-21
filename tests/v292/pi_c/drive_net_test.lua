local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261220-021525-H-Wuber-Drive-Net-lua.lua
local test, eq, ok, settle = T.test, T.eq, T.ok, T.settle
local ANA, BEA, PIA = "Ana Smith", "Bea Jones", "Pia Rose"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

test("pitrickle PassHeard triggers beacon check on non-captain driver window", function()
	local w = T.newWorld()
	local ana = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", saved = { Wuber = { chars = { [key(ANA)] = {
		crew = { { name = BEA, role = "lock", app = true }, { name = PIA, role = "helper", app = true } },
		captain = "", wizard = true } } } } })
	local bea = w:addClient(BEA, { spot = "Orgrimmar", class = "WARLOCK", saved = { Wuber = { chars = { [key(BEA)] = {
		crew = { { name = ANA, role = "lock", app = true }, { name = PIA, role = "helper", app = true } },
		captain = ANA, wizard = true } } } } })
	local pia = w:addClient(PIA, { spot = "Orgrimmar", class = "PRIEST" })
	w:group({ BEA, ANA, PIA })
	settle(w)
	ana.W.Drive.SetOpen(true)
	bea.W.Drive.SetOpen(true)
	w:advance(3)
	eq(bea.W.Drive.NetDriver(), true, "setup: Bea leads and owns the beacon")
	ok(bea.W.Drive.net.attached, "setup: Bea is attached to Net")
	eq(bea.W.Drive.NetBeacon().showPass, nil, "setup: passphrase starts off")
	local sigBefore = bea.W.Drive.net.sig
	bea.W.Drive.PassHeard(key(ANA), "1")
	eq(bea.W.PassphraseOn(), true, "setup: PassHeard flipped passphrase on")
	eq(bea.W.Drive.NetBeacon().showPass, true, "setup: beacon reflects new showPass")
	ok(bea.W.Drive.net.sig ~= sigBefore, "PassHeard should trigger checkBeacon and update the beacon signature")
	T.clean(w)
end)
