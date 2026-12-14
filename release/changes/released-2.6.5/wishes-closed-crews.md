For: drivers
Changelog: Warlocks who are online with their crew in the group and not driving get a quiet note when two or more riders pin a wish for the same place, with an Open my shift button. At most once per place an hour and three times an hour, and off when Show what riders want is turned off.
# Wuber/UI/Driver/Demand.lua:424-515 (maybeCrewWishToast: quiet "ask" toast "2 riders want Gadgetzan" with [Open my shift] calling D.SetOnline(true); requires watchBounty not false, not IsOpen, DR.on and Mode == "sell" and not CrewShort, IsWarlock and IsCaptain, not in combat or an instance; WISH_HOUR = 3600 per place and WISH_MAX_HOUR = 3 per hour saved in W.db.drive.wishToast)
Player text: Warlocks who are online with their crew in the group and not driving get a note when two or more riders pin a wish for a place, with an Open my shift button.
# Wuber/UI/Driver/Demand.lua:454-511 (guards and UI.Toast with [Open my shift] button)
Restart: no
