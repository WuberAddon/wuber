For: drivers
Changelog: New setting for drivers whose clickers are friends nearby: "Open with my crew on call". You are listed as busy and invite your crew when a rider is waiting.
Player text: New setting in Driving (Advanced), off by default: **Open with my crew on call**. Requires at least two saved Crew members; riders see you as busy ("crew on call: a short extra wait"), the Drive screen reminds you whom to invite when a rider is waiting, and the Clickers board still works.
# Wuber/Drive/Core.lua:96 (crewOnCall = false default)
# Wuber/UI/Settings/Rows.lua:1189-1220 (Driving Advanced toggle, greyed until 2 saved Crew members)
# Wuber/Drive/Service.lua:161-265 (CrewParked / CrewHold / CrewParkedLine; CFG field 13 "2"/"3" read as off by 2.5.0-2.6.1 crew windows)
# Wuber/UI/Rider/Cards.lua:558 (Busy · crew on call: a short extra wait chip)
# Wuber/Net/Clickers.lua:124-126 (Clickers board ask allowed while on call)
Restart: no
