For: everyone
Changelog: Four fixes. Two Warlocks in one crew: if the game takes the Soul Shard when the portal opens, a summon that worked is no longer marked as failed, and the same rider is not offered a second one. "Heard in chat" no longer lists adverts for a carry, a farm, a boost or a dungeon run that also mention a summon, and it understands two more ways of selling one. After three whispers in a minute its Whisper buttons turn grey, the tooltip says about how long until the next one, and they come back by themselves. In Korean at the largest window the "Say thanks" question no longer touches the line under it.
# Wuber/Drive/Cast.lua (UNIT_SPELLCAST_CHANNEL_STOP: known only when shardsMid >= shards)
# Wuber/Drive/Careful.lua (NOT_SELLER, plainAdvert: "cheapest", a last "pls" after a price)
# Wuber/Net/Heard.lua (Heard.CapLeft), Wuber/UI/Rider/HeardRows.lua (capWords, wakeAfterCap)
# Wuber/UI/Rider/Done.lua (buildThanks: the question's drawn height)
# tests/drive270/second_warlock_test.lua, tests/heard/seller_audit_test.lua, tests/heard/c_ui_test.lua, tests/heard/g_thanks_layout_test.lua
Player text: none
Restart: no
