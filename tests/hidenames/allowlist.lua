-- (2.7.1) Where a name is taken apart on purpose and NOT through W.ShowName ("Streaming: hide names"). Every entry says why:
-- it is sent, saved, matched, the player's own, the function that gives the name, or no name at all. A line that draws
-- another player's name goes through W.ShowName (or W.ShowService, DR.WhoShown, DR.ShortShown), never in this list.
-- A new entry needs a reason a reviewer can check; tests/hidenames/bypass_test.lua fails on any W.Short( W.Full(
-- DR.ShortOf( DR.WhoIs( outside it.
return {
	{ file = "Core/Base.lua", has = "local s = W.Short(n)", why = "the credits list the shipped Pioneer names; not another player" },
	{ file = "Core/Runtime.lua", has = "function W.Full(name)", why = "the function itself" },
	{ file = "Core/Runtime.lua", has = "function W.Short(name)", why = "the function itself" },
	{ file = "Core/Runtime.lua", has = "-- W.Short(name) (first name)", why = "a comment" },
	{ file = "Core/Runtime.lua", has = "local plain = form ==", why = "W.ShowName's own switch-off answer" },
	{ file = "Core/Wrapped.lua", has = "out.topDriver = td and", why = "the stored recap text; its drawers (UI/Rider/Wrapped.lua, UI/Weekly.lua) alias it with W.ShowName" },
	{ file = "Drive/Bell.lua", has = "local function me()", why = "my own name" },
	{ file = "Drive/Bell.lua", has = "if ok and W.Plain(is) == true then return W.Full(m.name) end", why = "the lead's name goes into the BH/BE net messages" },
	{ file = "Drive/Careful.lua", has = "local short = (type(W.Short)", why = "the key a sender is remembered by" },
	{ file = "Drive/Cast.lua", has = "local who = W.Short(name)", why = "an outgoing group chat macro line (sayCallout); when Streaming: hide names is on it returns before calling W.Short" },
	{ file = "Drive/Chat.lua", has = "function DR.ShortOf(key)", why = "the function itself: whisper words use it; screens use DR.ShortShown" },
	{ file = "Drive/Chat.lua", has = "local real = DR.ShortOf(key)", why = "DR.ShortShown's own switch-off answer" },
	{ file = "Drive/Chat.lua", has = "if thanks then return DR.ShortOf(k)", why = "text whispered to the rider" },
	{ file = "Drive/Chat.lua", has = "return DR.ShortOf(k) or out().L[\"any of us\"], true", why = "text whispered to the rider" },
	{ file = "Drive/Chat.lua", has = "return DR.ShortOf(W.Key(v) or v) or W.Short(v)", why = "the whisper templates" },
	{ file = "Drive/Chat.lua", has = "name = c and c.name and W.Short(c.name)", why = "the whisper templates" },
	{ file = "Drive/Chat.lua", has = "caster = who(c and c.caster)", why = "the whisper templates" },
	{ file = "Drive/Cut.lua", has = "parts[#parts + 1] = W.Full(r.name)", why = "CutText is said to the party" },
	{ file = "Drive/Kitchen.lua", has = "caster = W.Short(nameOf(", why = "a net message" },
	{ file = "Drive/Log.lua", has = "local short = W.Short(s)", why = "the stored thank-you name" },
	{ file = "Drive/Service.lua", has = "function DR.WhoIs(key)", why = "the function itself: whisper words use it; screens use DR.WhoShown" },
	{ file = "Drive/Service.lua", has = "if key == myKey() then return W.Full(W.myName", why = "my own name" },
	{ file = "Drive/Service.lua", has = "if peer then return W.Full(peer.name) end", why = "the function DR.WhoIs" },
	{ file = "Drive/Service.lua", has = "if m then return W.Full(m.name) end", why = "the function DR.WhoIs" },
	{ file = "Drive/Service.lua", has = "if captain ~= \"\" and W.Key(captain) == key then return W.Full(captain) end", why = "the function DR.WhoIs" },
	{ file = "Drive/Service.lua", has = "local real = DR.WhoIs(key)", why = "DR.WhoShown's own switch-off answer" },
	{ file = "Drive/Service.lua", has = "parts[#parts + 1] = DR.WhoIs(myKey())", why = "my own name" },
	{ file = "UI/Kit.lua", has = "or W.Short(v.driver)", why = "a placeholder word (a driver) when the ride has no driver name; no name" },
	{ file = "Core/Runtime.lua", has = "local full, short = W.Full(name), W.Short(name)", why = "W.ShowService swaps the name inside a service text for the alias; it only runs while names are hidden" },
	{ file = "Net/Rides.lua", has = "r.payee, r.payto = payee, W.Short(payee)", why = "the name saved with the ride" },
	{ file = "UI/Rider/Ride.lua", has = "or W.Short(W.L[\"Someone\"])", why = "a placeholder word, not a name" },
	{ file = "UI/Rider/Trips.lua", has = "or W.Short(W.L[\"a driver\"])", why = "a placeholder word, not a name" },
}
