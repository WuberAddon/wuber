-- The made-up customers of the two gallery scenes (tests/gallery/screens/customers.lua, customers_note.lua). Not a test file.
-- set(g, d): d.list = { { name, rides = how many, ago = seconds, place, copper, note, gift,
--   blocked = why, owes, held, mail, state = in the queue now, getapp } }; crew = the names of my crew; basic: Simple, no Advanced
local HOUR = 3600
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
return { key = key, set = function(g, d)
	local W, DR = g.W, g.W.Drive
	W.SetAdvanced(d.basic ~= true)
	local now = g.env.time()
	local rides, mail, crew = {}, {}, {}
	DR.customers = {}
	for i = #(d.list or {}), 1, -1 do
		local c = d.list[i]
		local ago = c.ago or i * 5 * HOUR
		for n = c.rides or 1, 1, -1 do
			rides[#rides + 1] = table.concat({ now - ago - (n - 1) * 26 * HOUR, c.copper or 5000, c.name, c.place or "Orgrimmar", "t", 5000 }, ",")
		end
	end
	DR.Log().rides = rides
	for _, c in ipairs(d.list or {}) do
		if c.note then DR.SetNote(c.name, c.note) end
		if c.gift then DR.SetGifted(c.name) end
		if c.owes then DR.MailOwes({ name = c.name, key = key(c.name) }, 50000) end
		if c.held then DR.SetServeHold(c.name, true) end
		if c.blocked then DR.Blacklist(c.name, c.blocked) end
		if c.state then
			DR.SyncRoster = function() end -- (nobody of them is in a real group: they would be dropped)
			DR.customers[key(c.name)] = { name = c.name, key = key(c.name), state = c.state, source = "whisper", at = g.env.GetTime(), price = 5000, paid = 0, order = 1, getapp = c.getapp }
		end
		mail[key(c.name)] = c.mail
	end
	for _, name in ipairs(d.crew or {}) do crew[key(name)] = true end
	if next(mail) then DR.MailNote = function(name) return mail[key(name or "")] end end
	if next(crew) then DR.IsCrewKey = function(k) return crew[k] == true end end
end }
