For: everyone
Changelog: Wuber no longer takes chat channels /1 or /2 when General or Trade is missing, and gives those numbers back so General and Trade return to them.
Player text: Wuber never takes chat channels /1 or /2. If General or Trade is missing, Wuber waits for them and joins its own channel after them.
# Wuber/Net/Base.lua (KEEP_FREE, gameNumbersFree in joinReady, giveBackGameNumbers in W.CheckChannel), Wuber/Net/Channels.lua (joinName); tests/net/channels_keep_general_trade_test.lua
Restart: no
