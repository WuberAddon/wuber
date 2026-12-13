For: everyone
Changelog: Small hidden channels again: Wuber uses a small hidden chat channel on top of its hidden whispers, so drivers show up sooner. If the game switches a channel off, Wuber moves to the next name by itself and never goes back to the old one; if two are switched off within a day, it stops using channels until the next version and carries on with whispers alone. Nothing from these channels shows in chat.
# Wuber/Net/Channels.lua (new): the name walk (Mod.Name, current, kill, sync), the breaker (CHK.KILLS_MAX = 2 in CHK.KILL_WINDOW = 86400 s, until the next W.VERSION), the channel's own budget (CHK.PER_MIN = 6, CHK.SLOW_PER_MIN = 3 for CHK.SLOW = 600 s after a throttle); saved in WuberDB.chanCycle
# Wuber/Net/Base.lua isOurChannel (every name of the walk), W.CheckChannel (sync first; no join while off), barChannel and Mod.joinRefused (a refused or lost name dies instead of the waits); the spare-name switch is removed
# Wuber/Net/Transport.lua transmit (a channel message over the budget, or throttled by the game, is dropped at once)
Player text: Wuber uses small hidden chat channels again, and moves on by itself when the game switches one off.
Restart: yes
