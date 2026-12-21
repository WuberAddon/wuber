local T = ...
local test = T.test

test("pi292 Drive.AutoReply: PortalAsk accepts 'port 2 <place>' like 'port to <place>'", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", shards = 10 })
	w:advance(15)
	local DR = a.W.Drive
	local o = DR.opts()
	o.watchPublic, o.autoPublic, o.answerPortals = true, true, true
	T.ok(DR.SetOpen(true), "driver is open")
	w:advance(3)

	T.eq(DR.PortalAsk("port to org"), "Orgrimmar", "port to org matches")
	T.eq(DR.PortalAsk("portal 2 org"), "Orgrimmar", "portal 2 org matches")
	T.eq(DR.PortalAsk("port 2 org"), "Orgrimmar", "port 2 org should also match")

	T.clean(w)
end)
