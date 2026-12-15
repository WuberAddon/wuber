For: drivers
Changelog: While you are open, a sound plays when a new customer joins your raid. Your crew and your alert character make none.
# Wuber/Drive/Leads.lua:429 (RaidJoinSound: only in a raid, open, driver role; the first roster read is silent; 1.5 s apart)
# Wuber/Drive/Leads.lua:443 (DR.NeverRider skips yourself, crew, the alert character and helpers: Wuber/Drive/Queue.lua:277)
# Wuber/Drive/Queue.lua:1182 (called on each roster update); Wuber/Core/Runtime.lua:404 and :414 (sound 881, only with Wuber's sounds on)
# Not heard in the real game yet.
Player text: none
Restart: no
