For: everyone
Changelog: Wuber no longer takes chat channels /1 or /2 when General or Trade is missing, and gives those numbers back so General and Trade return to them. After a /reload Wuber now uses its own faction channel again instead of the old WuberNet channel, and it never leaves General, Trade, Services or any other channel that is not its own.
Player text: Wuber never takes chat channels /1 or /2. If General or Trade is missing, Wuber waits for them and joins its own channel after them. After a /reload Wuber stays on its own faction channel, and it never leaves General, Trade, Services or any other channel that is not its own.
# Wuber/Net/Base.lua (KEEP_FREE, gameNumbersFree in joinReady, giveBackGameNumbers in W.CheckChannel, leaveOurs), Wuber/Net/Channels.lua (joinName, sync), Wuber/Net/ChannelSlots.lua (leave); tests/net/channels_keep_general_trade_test.lua, tests/net/faction_channel_reload_273_test.lua
Restart: no
