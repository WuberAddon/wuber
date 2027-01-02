local D = dofile("tests/gallery/screens/crew.lua")
local Made = assert(loadfile("tests/v3_crew/scene.lua"))()
local set = D.data
local function part(name) return function(g) local v = g.W.Driver.ui.subs.crew Made.reveal(g, v.column, name and v[name]) end end
local NIA, BOB, IVY = { "Nia Walker", "lock", { shards = 12 } }, { "Bob Stone", "helper" }, { "Ivy Dusk", "helper" }
D.id, D.allow = "web_crew", nil
D.data = function(g)
	set(g)
	local own = {}
	for _, n in ipairs(g.data.mine or {}) do own[Made.key(n)] = true end
	g.W.Drive.BookOwn = function(k) return own[k] == true end
end
D.states = {
	{ id = "ready", data = { crew = { NIA, BOB }, share = true, mine = { "Nia Walker", "Bob Stone" } }, after = part(), shows = { "Your crew", "Crew ready" } },
	{ id = "members", data = { crew = { NIA, BOB, IVY }, share = true, mine = { "Nia Walker", "Bob Stone", "Ivy Dusk" } }, after = part("members"), shows = { "Your crew" } },
	{ id = "split", data = { crew = { NIA, BOB }, share = true, advanced = true, mine = { "Nia Walker", "Bob Stone" } }, after = function(g)
		part("split")(g)
		local s = g.W.Driver.ui.subs.crew.column.scroll
		s:ScrollTo(s.max, true)
		g.wait(1)
	end, shows = { "Your crew", "Fair split" } },
}
return D
