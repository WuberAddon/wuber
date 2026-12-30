-- The Customers page may be drawn before the window has given it a width: nothing is laid out then, and nothing breaks when a customer
-- changes meanwhile. With its width the rows stand as always.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Made = assert(loadfile(T.dir .. "/v3_customers/scene.lua"))()

test("v300 customers early: a customer who changes while the page has no width yet breaks nothing, and the rows come right with it", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.db.coach, W.db.sizeAsked = true, true
	T.openDrive(a)
	Made.set({ W = W, env = a.env }, { list = { { name = "Dan Rider", rides = 3, ago = 600 }, { name = "Eve Night" } } })
	-- the list has no width while the page is made
	local none = true
	local real = W.Theme.List
	W.Theme.List = function(...)
		local l = real(...)
		local wide = l.GetWidth
		l.GetWidth = function(self) if none then return 0 end return wide(self) end
		return l
	end
	D.ShowScreen("customers")
	local page = D.ui.subs.customers
	eq(#page.pool.list, 2, "control: two rows are made")
	eq(page.pool.list[1].wideAt, nil, "control: not laid out")
	DR.SetNote("Dan Rider", "Tips well")
	D.RefreshNow()
	w:advance(1)
	eq(#w.errors, 0, "no Lua error: " .. tostring(w.errors[1]))
	none = false
	page.list:Again()
	D.RefreshNow()
	w:advance(1)
	local row = page.pool.list[1]
	ok(row.wideAt and row.wideAt > 100, "laid out with the width")
	ok(row.note:IsShown() and row:GetHeight() > page.pool.list[2]:GetHeight(), "with room for the note")
	T.clean(w)
end)
