-- tests/lib/rings_off.lua: for tests that pin the behaviour of the OFF path (the build ships ON since 2.6.4).
--   local ringsOff = dofile(T.dir .. "/lib/rings_off.lua")(T)
--   local w = ringsOff(T.newWorld(...))   -- every client added to this world loads with both Leylines switches off
return function(T)
	local R = dofile(T.dir .. "/lib/rings.lua")(T)
	return function(w)
		local add = w.addClient
		w.addClient = function(self, name, opts)
			local o = {}
			for k, v in pairs(opts or {}) do o[k] = v end
			o.rewrite = o.rewrite and R.compose(R.off, o.rewrite) or R.off
			return add(self, name, o)
		end
		return w
	end
end
