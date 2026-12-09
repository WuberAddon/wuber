For: everyone
Changelog: Drivers' replies now give the short name to whisper back (like "summon UC") and say where the Warlock is, so you know you'll be summoned to them.
# Wuber/Core/Places.lua:50-83 (short field on places with a common short name), Wuber/Drive/AutoReply.lua:170-200 (shortPlace, saidLf check for "summon <short>", new DR.ReplyText and DR.DealText), Wuber/Drive/Careful.lua:235-245 (accept "summon IF" in whispers), Wuber/Drive/Places.lua:1047-1052 (DR.DestIn "summon if" -> "Ironforge"), Wuber/Drive/Queue.lua:380-386 (askedFor fallback via DR.DestIn)
Player text: Drivers' replies now give the short name to whisper back (like "summon UC") and say where the Warlock is, so you know you'll be summoned to them.
Restart: no
