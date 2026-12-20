For: riders and drivers
Changelog: 2.9.1 adds WUBER HOUR (4:20pm-5:20pm realm time, 67s fare cap, top of rider list, half-price 2g 50s BALLER tip with 3 GLOW UP bars, driver and rider badges, shared 4:20pm advert with daily cooldown waiver), smoother Living Themes with crossfading flipbooks, drifting material layers and a 0-40% Glass card transparency slider in Settings > This window, Take turns for multi-Warlock crews in Settings > Driving, Request first-click overlay polish, and deferred login loading that cuts login memory use by about 70%.
# Wuber/Core/Base.lua:872 (glass default 20), 878-879 (BALLER_HOUR_TIP 25000, WUBER_HOUR_PRICE 6700), 892-931 (RealmClock, WuberHourWindow 16:15-16:19 pre / 16:20-17:19 active), 1044-1047 (wuberHourAuto/JoinDay/SkipDay/AdvertDay)
# Wuber/Core/Stats.lua:437-438 (wuberhour_rider, wuberhour_driver badges); Wuber/Media/ms_wuberhour_drive.tga, ms_wuberhour_ride.tga
# Wuber/Drive/Service.lua:603-718 (WuberHourActive, EffectivePrice 67s cap, CheckWuberHourNudge); Wuber/Net/Outreach.lua:73-75, 167-207 (4:20pm advert and 1-per-day cooldown waiver)
# Wuber/Net/DriverList.lua:136, 192 (top of rider list); Wuber/UI/Rider/Cards.lua:464-468 (gold WUBER HOUR badge); Wuber/UI/Rider/Confirm.lua:835-848 (WUBER HOUR confirm banner); Wuber/UI/Rider/Ride.lua:788-868 (half-price 2g 50s BALLER button and tooltip); Wuber/Drive/Glow.lua:173 (3 GLOW UP bars on 2g 50s WUBER HOUR BALLER tip)
# Wuber/FX/Living/Motion.lua, Wuber/Theme/Skins/*.lua, Wuber/Media/skins/layer_*_[1-3].tga (smooth crossfade flipbooks and 3 drifting material layers)
# Wuber/UI/Settings/ThemePicker.lua:623-685, 772-773 (Glass 0-40% slider in Settings > This window); Wuber/UI/Settings/Pages.lua:317-333 (live Glass backdrop sync)
# Wuber/Drive/Core.lua:97-101, Wuber/UI/Settings/Rows.lua:1175-1195 (Take turns and WUBER HOUR settings in Settings > Driving)
# Wuber/UI/Secure.lua, Wuber/UI/Rider/Confirm.lua (Request first-click overlay alignment and settle polish)
# Wuber/UI/Window.lua, Wuber/Theme/Skins/Registry.lua, Wuber/FX/Living/Particles.lua, tests/fixtures/scene-budgets.lua (login_kb 9550 -> 2890 KB, ~70% reduction)
Player text: WUBER HOUR runs daily 4:20pm-5:20pm realm time with a 67s cap, top-of-list placement, half-price 2g 50s BALLER tips (3 GLOW UP bars), new badges, and a 4:20pm advert nudge. Also includes smoother Living Themes with Glass transparency, Take turns for multi-Warlock crews, Request first-click polish, and ~70% lower login memory.
Restart: yes
