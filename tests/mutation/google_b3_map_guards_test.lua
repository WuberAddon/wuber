local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- guards Wuber/UI/Map/Map.lua:322 (BookPlace resolves canonical place via W.ExactPlace)
test("mutation b3 map BookPlace resolves alias via W.ExactPlace", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local shownScreen, shownArg
	local origShow = r.W.UI.Show
	r.W.UI.Show = function(screen, arg)
		shownScreen, shownArg = screen, arg
		return origShow(screen, arg)
	end
	local res = r.W.Map.BookPlace("org")
	eq(res, true, "BookPlace succeeds")
	eq(shownScreen, "book", "opens book screen")
	eq(shownArg, "Orgrimmar", "canonical place name is passed to UI.Show")
	T.clean(w)
end)

-- guards Wuber/UI/Map/Map.lua:330 (BookPlace in combat shows Leave combat first toast)
test("mutation b3 map BookPlace in combat shows Leave combat first toast", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local toastMsg, toastKind
	r.W.UI.Toast = function(msg, kind)
		toastMsg, toastKind = msg, kind
	end
	w:enterCombat(r)
	local res = r.W.Map.BookPlace("Orgrimmar")
	eq(res, false, "BookPlace refused in combat")
	eq(toastMsg, "Leave combat first", "combat toast is shown")
	eq(toastKind, "warn", "combat toast is warn")
	T.clean(w)
end)
