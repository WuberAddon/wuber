For: everyone
Changelog: Added the Scroll of Liminal Passage driver protection banners (kick & block, hop-fee trade prompt, warn-only early-arrival notice), block list reason and date with one-click Unblock, Settings toggles (opt-in hop route off by default, 50s default hop fee, auto-block abusers on by default), and the Wuber-to-Wuber Scroll Hop card for Mages in all 9 languages.
Player text: **Scroll of Liminal Passage:** drivers are protected against summon-scroll abuse by default (with one-click kick & block, hop-fee prompt in trade, and a warn-only notice if a Mage arrives early without a summon), can manage blocks with reason and date, and can optionally enable resting Scroll Hop bookings for Mages with Wuber (50s default fee) from Settings.
# Proof: Wuber/UI/Settings/Rows.lua:1239-1266 (drive.allowScrollHop off by default, drive.scrollHopFee defaults to 5000c/50s, drive.scrollProtection on by default)
# Proof: Wuber/UI/Driver/Draw.lua:525-755 (D.DecideScrollBanner and drawScrollBanners render red seen-cast abuse/hop-fee banners and amber warn-only early-arrival banner with one-click Block and Dismiss, never auto-blocking)
# Proof: Wuber/UI/Driver/Messages.lua:660-690 (D.screens.blocked renders reason + short date and calls DR.Unblock on one-click Unblock)
# Proof: Wuber/UI/Rider/ScrollHop.lua:69-196 (Mod.DecideCard and Mod.HomeSlot render distinct Scroll Hop card for Mages only behind W.SCROLL_HOP_ON, never added to W.drivers)
# Proof: Wuber/UI/Secure.lua:167-180,300-303,505-545 (WuberScrollKickButton and WuberScrollHopButton created at login, placed out of combat)
Restart: yes
