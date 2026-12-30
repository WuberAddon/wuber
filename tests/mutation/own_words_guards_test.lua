-- The guards of DR.TakeTemplate (Wuber/Drive/Chat.lua): whose words a message holds, by who sent them and when they were written.
local T = ...
local test, eq = T.test, T.eq
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)

test("mutation own words: only a window marked as my own replaces what I typed, and only with words written later", function()
	local w, d, DR = S.start({ riders = { S.FAY } })
	local K, mate = "thanks", d.W.Key(S.CAM)
	local real, own = DR.BookOwn, false
	DR.BookOwn = function(k) if k == mate then return own end return real(k) end
	local texts = DR.db.templates
	eq(DR.TakeTemplate(K, "From the crew", mate, nil), true, "nothing of mine: taken")
	eq(texts[K], "From the crew", "and shown")
	eq(DR.TakeTemplate(K, "Newer from the crew", mate, nil), true, "words of the crew follow the crew")
	eq(DR.SetTemplate(K, "Typed by me"), true, "setup: I type my own")
	local at = DR.TemplateTime(K)
	eq(at > 0, true, "with the time")
	for _, odd in ipairs({ "", "x", "-5", "1e99", "nan", "99999999999999", tostring(at - 1), tostring(at), tostring(at + 100) }) do
		eq(DR.TakeTemplate(K, "Not mine", mate, odd), false, "a crew mate's, time " .. odd)
	end
	own = true
	for _, odd in ipairs({ "", "x", "-5", "1e99", "nan", "99999999999999", tostring(at - 1), tostring(at) }) do
		eq(DR.TakeTemplate(K, "Not newer", mate, odd), false, "my own window's, time " .. odd)
	end
	eq(texts[K], "Typed by me", "my words stand")
	eq(DR.TakeTemplate(K, "Typed later", mate, tostring(at + 100)), true, "my own window's later words")
	eq(texts[K], "Typed later", "are taken")
	T.clean(w)
end)
