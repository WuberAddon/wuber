For: drivers
Changelog: Automatic public-chat and portal invites relayed from a crew clicker now offer "Oops, wrong invite" in the rider's Options menu and keep the original chat message for reporting.
Player text: Automatic invites relayed from a crew clicker now offer "Oops, wrong invite" in the rider's Options menu and keep the original chat message when available.
# Wuber/Drive/Queue.lua:1575-1592 (relayRequest sets made.auto = "public", made.autoMsg from lead msg, and calls DR.CountAuto)
# Wuber/Drive/Leads.lua:307-313 (DR.Heard backfills c.msg and c.autoMsg if HRD arrives after ASK)
# Wuber/Drive/Careful.lua:382-421 (DR.CanOops and DR.Oops)
Restart: no
