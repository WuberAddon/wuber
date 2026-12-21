local T = ...
local test, eq = T.test, T.eq

test("v292 pi Core.Locale: broken positional translation falls back to English and is noted", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	W.Locale.Use("deDE", function(L)
		L["%s is on the way"] = "%2$s ist unterwegs"
		L["%d shards"] = "%2$d Splitter"
		L["%s is here"] = "%0$s ist hier"
	end)
	eq(W.Lf("%s is on the way", "Anita Lift"), "Anita Lift is on the way", "W.Lf falls back to English")
	eq(W.Locale.fallbacks[1], "%s is on the way", "W.Lf notes the broken key")
	W.Locale.fallbacks = {}
	eq(W.Lf("%s is here", "Anita Lift"), "Anita Lift is here", "W.Lf falls back on %0$s")
	eq(W.Locale.fallbacks[1], "%s is here", "W.Lf notes the %0$s key")
	W.Locale.fallbacks = {}
	eq(W.Plural(3, "%d shard", "%d shards"), "3 shards", "W.Plural falls back to English")
	eq(W.Locale.fallbacks[1], "%d shards", "W.Plural notes the broken plural key")
	W.Locale.fallbacks = {}
	-- Direct W.Format callers keep receiving raw fmt on out-of-range positional placeholder.
	eq(W.Format("%2$s ist unterwegs", "Anita Lift"), "%2$s ist unterwegs", "direct W.Format keeps fmt")
	W.Locale.Use("enUS")
	T.clean(w)
end)
