-- tests/v3_slots/setup.lua: scenes for the slot tests: a rider, one or two drivers whose offers a test changes (tests/attacks/
-- contracts.lua, C.scene), and bare buttons that stand for a page's own.
return function(T)
	local H, ok = T.H, T.ok
	local A = dofile(T.dir .. "/lib/attacks.lua")(T)
	local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
	local X = { C = C }

	-- S as C.scene's, the window closed; S.errors: what W.Error was told
	function X.scene(opts)
		local S = C.scene(opts)
		S.UI, S.W, S.env = S.r.W.UI, S.r.W, S.r.env
		S.errors = {}
		S.w:advance(2)
		S.offer = { key = S.akey, price = C.SHOWN, place = C.PLACE }
		return S
	end
	-- a drawn button of a page, 200 by 40, its left bottom corner at x, y
	function X.button(S, x, y, parent)
		local b = S.env.CreateFrame("Button", nil, parent or S.env.UIParent)
		b:SetSize(200, 40)
		b:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", x or 300, y or 300)
		b:EnableMouse(true)
		b:Show()
		return b
	end
	-- something that floats over the page
	function X.cover(S, x, y, w, h, level)
		local f = S.env.CreateFrame("Frame", nil, S.env.UIParent)
		f:SetSize(w or 60, h or 80)
		f:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", x, y)
		f:SetFrameLevel(level or 50)
		f:EnableMouse(true)
		return f
	end
	function X.settle(S) S.w:advance(0.8) end
	-- one press of the mouse at a point; what the rider sent and was told by it
	function X.press(S, x, y)
		C.mark(S)
		S.toasts = S.toasts or {}
		for i = #S.toasts, 1, -1 do S.toasts[i] = nil end
		C.press(S, x, y)
		local sent = C.sent(S)
		return sent, S.toasts[#S.toasts]
	end
	function X.click(S, b)
		local r = H.rect(b)
		return X.press(S, r.l + r.w / 2, r.b + r.h / 2)
	end
	function X.asked(S, sent, n, what)
		ok(#sent.asks == n, ("%s: asks %d (asked %d; %s)"):format(what, n, #sent.asks, tostring(S.toasts[#S.toasts])))
	end
	-- the rider's addon learns the change; the test's button still says the old offer
	function X.learn(S, change, known)
		change(S)
		for _ = 1, 300 do
			S.w:advance(0.1)
			if known(S) then return end
		end
		error("control: the change never reached the rider", 2)
	end
	function X.priceIs(S, copper)
		X.learn(S, function() S.a.offer.price = copper end, function() return S.W.drivers[S.akey].price == copper end)
	end
	return X
end
