For: drivers
Changelog: A sound plays when a new chat request lands on your list, and again when that player asks again, which also makes the request fresh. Chat requests clear after a minute (requests whispered to you still stay three minutes). A request you lost to another group is dimmed and clears itself after half a minute.
Player text: A sound plays when a new chat request lands on your list, and again when that player asks again, which also makes the request fresh. Chat requests clear after a minute (requests whispered to you still stay three minutes). A request you lost to another group is dimmed and clears itself after half a minute.
Restart: no
# Proof: chat request TTL 60s at Wuber/Drive/Queue.lua:71,1942 and Wuber/Drive/Leads.lua:379
# Proof: whisper lead TTL 180s at Wuber/Drive/Leads.lua:355,377
# Proof: sniped (already in a group) lead TTL 30s at Wuber/Drive/Leads.lua:356,376 and dimmed to alpha 0.5 at Wuber/UI/Driver/Rows.lua:1037
# Proof: re-ask refresh threshold 20s at Wuber/Drive/Leads.lua:357,385 and sound gap 3s at Wuber/Drive/Leads.lua:358,368
