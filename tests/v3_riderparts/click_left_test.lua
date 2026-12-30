-- (3.0.0) The right sum stands in the open trade: under the trade window and on the ride's page Wuber says only what is left to do, the click on
-- Trade. A copper more or less and it says again what to type. Only words: nothing in the trade is touched. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local MIA = "Mia Runner"

local WORDS = {
	enUS = "Click Trade in the trade window", deDE = "Klicke im Handelsfenster auf Handeln", frFR = "Cliquez sur Échanger dans la fenêtre d'échange",
	esES = "Pulsa Comerciar en la ventana de intercambio", esMX = "Haz clic en Comerciar en la ventana de intercambio", ptBR = "Clique em Negociar na janela de negociação",
	ruRU = "Нажмите «Обмен» в окне обмена", koKR = "거래창에서 거래를 클릭하세요", zhCN = "在交易窗口中点击交易", zhTW = "在交易視窗點擊「交易」",
}

local function trade(locale, fn)
	local plain = H.textMetrics
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080, locale = locale, languageOn = locale ~= "enUS" or nil })
	w:advance(15)
	H.textMetrics = TL
	local ran, err = pcall(function()
		local W = r.W
		W.db.tipPct, W.db.coach = 0, true
		W.ride = { id = "r6", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived", at = r.env.GetTime(), payee = MIA, summoner = MIA, service = "Mia's Rides" }
		w:addBot(MIA, { spot = "Orgrimmar" })
		H.state[r.env.TradeFrame].shown = true
		ok(w:openTrade(w:player(MIA), r.player), "setup: the trade opens")
		w:advance(2)
		ok(W.UI.IsShown() and W.UI.state.tab == "Ride", "setup: the ride's page is there")
		fn(w, r, W)
	end)
	H.textMetrics = plain
	if not ran then error(err, 0) end
	eq(#w.violations, 0, "no protected call: " .. tostring(w.violations[1]))
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end
local function big(W)
	for _, s in pairs(W.UI.state.screens) do if type(s) == "table" and s.action and s.action:IsVisible() then return s.action.label end end
	error("setup: the page's big sentence is not there", 0)
end
-- (what to type is a whole sentence only under the trade)
local function strip(r, text) return #r:findText(text, nil, true) > 0 end

for locale, words in pairs(WORDS) do
	test("v3 pay: the right sum is typed: only the click is left, " .. locale, function()
		trade(locale, function(w, r, W)
			local type_, page = W.FareSteps(5000), W.Lf("Type %s, click Trade", W.Money(5000))
			ok(strip(r, type_), "setup: nothing typed: what to type stands under the trade")
			eq(big(W):GetText(), page, "setup: and on the page")
			w:typeTradeMoney(r, 0, 50, 0)
			w:advance(0.6)
			eq(#r:findText(words, nil, true), 2, "the click alone, under the trade and on the page")
			ok(not strip(r, type_), "and nothing to type")
			eq(big(W):GetText(), words, "on the page too")
			eq(big(W):IsTruncated(), false, "whole")
			eq(r.env.GetPlayerTradeMoney(), 5000, "the gold is as it was typed")
			for _, sum in ipairs({ { 0, 50, 1 }, { 0, 49, 99 }, { 1, 0, 0 }, { 0, 0, 0 } }) do
				w:typeTradeMoney(r, unpack(sum))
				w:advance(0.6)
				ok(strip(r, type_), "another sum: what to type stands there again")
				eq(big(W):GetText(), page, "another sum: on the page too")
			end
		end)
	end)
end

test("v3 pay: a tip counts: the fare alone is not the right sum", function()
	trade("enUS", function(w, r, W)
		W.UI.SetTipPct(10)
		w:typeTradeMoney(r, 0, 50, 0)
		w:advance(0.6)
		ok(strip(r, W.FareSteps(5500)), "55 silver are due")
		w:typeTradeMoney(r, 0, 55, 0)
		w:advance(0.6)
		eq(#r:findText("Click Trade in the trade window", nil, true), 2, "with the tip")
	end)
end)
