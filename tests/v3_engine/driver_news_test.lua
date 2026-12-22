-- tests/v3_engine/driver_news_test.lua: a driver's news (a new title, the first fare, the Pioneer Driver claim) is counted and
-- remembered by the engine (Drive/Rank.lua), and the cards (UI/Moments.lua) only show it. The card file kept the count: with that file
-- rebuilt or missing, a first fare or a new title was lost for good and nothing said so.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(n, opts)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, opts)
	T.settle(w)
	T.goOnline(d)
	d.W.Char().rank = { n = n or 0, seen = {} }
	w:advance(1)
	return w, d, d.W, d.W.Drive
end

-- the driver's Wuber without the cards: their three functions do nothing, so whatever is remembered is the engine's
local function noCards(W)
	for _, name in ipairs({ "RankCard", "FirstFareCard", "PioneerClaimCard" }) do W.UI[name] = function() end end
end

local function heard(W)
	local got = {}
	W.Listen("DRIVE_NEWS", function(kind) got[#got + 1] = kind end)
	return got
end

test("v3 engine: the first fare is remembered without the cards, once, and only a real one", function()
	local w, _, W, DR = driver(1)
	noCards(W)
	local got = heard(W)
	W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, false, "t", 5000)
	W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "m", 5000)
	W.Fire("DRIVE_PAID", "Dan Miller", 0, 0, nil, true, "t", 0)
	eq(DR.FirstFareNews(), nil, "a crew mate's, one marked by hand and a free one are no first fare")
	W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	W.Fire("DRIVE_PAID", "Cal Hart", 9000, 0, nil, true, "t", 9000)
	eq(table.concat(got, ","), "firstFare", "said once")
	local news = DR.FirstFareNews()
	eq(("%s %d %s %d %d %s %d %s"):format(news.kind, news.copper, news.who, news.n, news.rung, news.title, news.nextAt, news.nextTitle),
		"firstFare 5000 Dan Miller 1 1 Learner 10 Cabbie", "everything the card draws")
	eq(DR.NewsSeen(news), true, "shown")
	eq(DR.FirstFareNews(), nil, "once per character")
	eq(DR.NewsUnseen(news), true, "a cinematic took the card away")
	eq(DR.FirstFareNews().copper, 5000, "it waits again")
	T.clean(w)
end)

test("v3 engine: a new title is remembered without the cards, and seen and unseen put back what was saved", function()
	local w, _, W, DR = driver(10)
	noCards(W)
	local got = heard(W)
	eq(DR.TitleNews(), nil, "nothing yet")
	W.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
	eq(table.concat(got, ","), "title", "said")
	local news = DR.TitleNews()
	eq(news.kind .. " " .. news.rung .. " " .. news.n .. " " .. news.title, "title 2 10 Cabbie", "everything the card draws")
	eq(W.Char().rank.cardSeen, nil, "looking is not showing")
	eq(DR.NewsSeen(news), true, "shown")
	eq(DR.TitleNews(), nil, "once per title")
	eq(DR.NewsUnseen(news), true, "taken away by a cinematic")
	eq(W.Char().rank.cardSeen, nil, "as it was saved before")
	eq(DR.TitleNews().rung, 2, "it waits again")
	W.Fire("DRIVE_RANK", 11, 2, "Cabbie", false)
	eq(#got, 1, "one more summon on the same title is no news")
	W.Fire("DRIVE_RANK", 50, 3, "Black Cab", true)
	eq(DR.TitleNews().rung .. " " .. DR.TitleNews().n .. " " .. DR.TitleNews().title, "3 50 Black Cab", "the newest title")
	eq(DR.NewsUnseen(news), false, "the old card changes nothing any more")
	T.clean(w)
end)

test("v3 engine: a driver with a title has no first-fare news", function()
	local w, _, W, DR = driver(1)
	noCards(W)
	W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	ok(DR.FirstFareNews(), "control: the first fare waits")
	W.Char().rank.n = 10
	W.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
	eq(DR.FirstFareNews(), nil, "a title came first")
	W.Char().firstFare, W.Char().firstFareSeen = nil, nil
	W.Fire("DRIVE_PAID", "Cal Hart", 5000, 0, nil, true, "t", 5000)
	eq(W.Char().firstFare, nil, "and a fare after it is not the first")
	T.clean(w)
end)

test("v3 engine: the line for the guild is offered once for each title and once for the first fare", function()
	local w, _, W, DR = driver(10)
	noCards(W)
	W.Fire("DRIVE_RANK", 10, 2, "Cabbie", true)
	local news = DR.TitleNews()
	eq(DR.NewsToShare(news), true, "not told yet")
	eq(DR.NewsShared(news), true, "told")
	eq(DR.NewsToShare(news), false, "not twice")
	eq(W.Char().rank.bragRung, 2, "saved where the older version keeps it")
	W.Char().rank = { n = 1, seen = {} }
	W.Fire("DRIVE_PAID", "Dan Miller", 5000, 0, nil, true, "t", 5000)
	news = DR.FirstFareNews()
	eq(DR.NewsToShare(news), true, "the first fare: not told yet")
	eq(DR.NewsShared(news), true, "told")
	eq(DR.NewsToShare(news), false, "not twice")
	eq(W.Char().firstFareBrag, true, "saved where the older version keeps it")
	for _, act in ipairs({ "NewsSeen", "NewsUnseen", "NewsShared" }) do
		local done, why = DR[act](nil)
		eq(tostring(done) .. " " .. tostring(why), "false gone", act .. " of nothing")
	end
	T.clean(w)
end)

test("v3 engine: the Pioneer Driver claim is the engine's count", function()
	local w, _, W, DR = driver(419)
	noCards(W)
	local got = heard(W)
	W.PIONEER_LEFT = 5
	W.Fire("DRIVE_RANK", 419, 6, "Master", false)
	eq(DR.ClaimNews(), nil, "419: not yet")
	eq(#got, 0, "nothing said")
	W.Char().rank.n = 420
	W.Fire("DRIVE_RANK", 420, 6, "Master", false)
	eq(table.concat(got, ","), "claim", "420: said")
	local news = DR.ClaimNews()
	eq(news.kind .. " " .. news.n, "claim 420", "the count")
	W.PIONEER_LEFT = 0
	eq(DR.ClaimNews(), nil, "no place left")
	W.PIONEER_LEFT = 5
	eq(DR.NewsSeen(news), true, "shown")
	eq(DR.ClaimNews(), nil, "once per character")
	eq(DR.NewsUnseen(news), true, "a new title pushed it away")
	eq(DR.ClaimNews().n, 420, "it waits again")
	T.clean(w)
end)

test("v3 engine: UI/Moments.lua keeps none of it: no saved mark of the driver's news is read or written there", function()
	local _, root = T.H.tocFiles("Wuber")
	local f = assert(io.open(root .. "/UI/Moments.lua", "rb"))
	local text = f:read("*a"):gsub("%-%-[^\n]*", "")
	f:close()
	for _, name in ipairs({ "firstFareSeen", "firstFareBrag", "cardRung", "cardSeen", "bragRung", "pioneerClaimSeen", "PIONEER_LEFT" }) do
		ok(not text:find(name, 1, true), "UI/Moments.lua names " .. name)
	end
end)
