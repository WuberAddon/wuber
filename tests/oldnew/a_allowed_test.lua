-- The list of messages changed on purpose (tests/oldnew/allowed.lua, X.allow in tests/lib/twin.lua): what it lets through, and
-- that each of its lines is about a script that is there. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local test, ok, eq = T.test, T.ok, T.eq

local function script(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.finish(w, d, r, 10000, 5)
	w:advance(5)
end

-- the list of changes made on purpose (allowed.lua): each names a script that is there and says why
test("allowed changes: every line of tests/oldnew/allowed.lua is about a script of this folder and gives its reason", function()
	local all = {}
	for _, f in ipairs({ "b_booking", "c_cancel", "c_refused", "d_queue", "e_crew", "f_raid", "g_free", "g_money", "g_pay", "h_finding", "h_rings",
		"h_where", "i_byhand", "i_reload", "j_hands", "j_home", "j_place", "k_fight", "k_language", "k_window" }) do
		all[#all + 1] = assert(T.readFile(T.dir .. "/oldnew/" .. f .. "_test.lua"), f)
	end
	for _, f in ipairs({ "captain_elsewhere", "reload_mid_summon" }) do -- (their scripts are compared like the ones here)
		all[#all + 1] = assert(T.readFile(T.dir .. "/v300/" .. f .. "_test.lua"), f)
	end
	all = table.concat(all, "\n")
	ok(type(X.allowed) == "table" and #X.allowed == table.maxn(X.allowed), "a list without holes (it may be empty)")
	for i, a in ipairs(X.allowed) do
		ok(type(a.script) == "string" and all:find('"' .. a.script .. '"', 1, true), "line " .. i .. ": no script is called " .. tostring(a.script))
		ok(a.side == "old" or a.side == "new", "line " .. i .. ": side")
		ok(type(a.road) == "string" and type(a.words) == "string" and a.words ~= "", "line " .. i .. ": road and words")
		ok(type(a.why) == "string" and #a.why > 10, "line " .. i .. ": why")
	end
end)

test("allowed changes: what is kept quiet for the comparison (X.LATER in tests/lib/twin.lua) is not in main yet", function()
	eq(#X.LATER, table.maxn(X.LATER), "a list without holes (it may be empty)")
	for _, l in ipairs(X.LATER) do
		local main = X.Base.dir() .. "/" .. l[1]
		if l.rule then
			ok(T.H.exists(main), l[1] .. " is not in main: a new file needs no rule = true in X.LATER")
			ok(not (T.readFile(main) or ""):find(l[2], 1, true), "main has this rule of " .. l[1] .. " now: take its line out of X.LATER: " .. l[2])
		else
			ok(not T.H.exists(main), "main has " .. l[1] .. " now: take its line out of X.LATER, and its messages are compared like all others")
		end
	end
end)

-- a message changed on purpose (tests/oldnew/allowed.lua): with its line the runs are the same, without it, or with another
-- change beside it, they are not; a line that finds nothing is an error
test("allowed changes: a change on the allowed list, and only that change, is let through", function()
	X.withOld(function()
		local function run(more)
			local w = X.world({ all = "old" }, { rewrite = function(addon, name, text)
				if addon ~= "Wuber" or name:gsub("\\", "/") ~= "Net/Rides.lua" then return text end
				local n, m
				text, n = text:gsub('W%.SendTo%(r%.addr, "T", r%.id, stars%)', 'W.SendTo(r.addr, "T", r.id, stars, "x")')
				eq(n, 1, "the stars' message is there")
				if more then
					text, m = text:gsub('W%.SendTo%(r%.addr, "L", r%.id%)', 'W.SendTo(r.addr, "L", r.id, "y")')
					ok(m >= 1, "the landing's message is there")
				end
				return text
			end })
			script(w)
			return X.record(w)
		end
		local function main() local w = X.world({ all = "old" }) script(w) return X.record(w) end
		local list = { { script = "one", side = "old", road = "addon messages", words = "(| T~1~[^~]+~%d)$", to = "%1~x", why = "a test of the list" } }
		local rec = { old = main(), new = run() }
		ok(X.differ(rec.old, rec.new), "without the line")
		X.allow("another script", rec, list)
		ok(X.differ(rec.old, rec.new), "the line is another script's")
		X.allow("one", rec, list)
		eq(X.differ(rec.old, rec.new), nil, "with the line")
		eq(pcall(X.allow, "one", rec, list), false, "the line used up: nothing left to change is an error")
		rec = { old = main(), new = run(true) }
		X.allow("one", rec, list)
		ok((X.differ(rec.old, rec.new) or ""):find("| L~1~", 1, true), "another change beside it is still seen")
		-- a message only this tree sends, taken out
		rec = { old = main(), new = main() }
		local rows = rec.new.rows[P.RIDER .. ", addon messages"]
		table.insert(rows, 2, { at = rows[1].at, words = "WUBER | WHISPER | NEW~1" })
		ok(X.differ(rec.old, rec.new), "one message more")
		X.allow("one", rec, { { script = "one", side = "new", road = "addon messages", words = "NEW~1$", why = "a test of the list" } })
		eq(X.differ(rec.old, rec.new), nil, "taken out")
	end)
end)
