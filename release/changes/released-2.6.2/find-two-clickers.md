For: drivers
Changelog: "Just me" now helps you find two clickers, and Invite my crew fills in the invite for you.
Player text: Picking **Just me** in driver setup now opens **Find two clickers**, showing clickers available on the Clickers board along with **Invite my crew** (which fills in the invite for you in the chat box for each saved crew member not in your group), **Ask my guild** (at most once every 10 minutes), and **Find clickers**. For non-Warlocks, the greyed **Just me** card now shows why under its title. The Ready card shows how many clickers are still needed with **Invite my crew** and **Find clickers**, and a refused Open for missing crew provides the same two buttons.
# Wuber/UI/Driver/Wizard.lua:51-54 (non-Warlock greyed Just me reason under title)
# Wuber/UI/Driver/Wizard.lua:438-497 ("Just me" opens Find two clickers with W.Clickers.AvailList, Invite my crew, Ask my guild, Find clickers)
# Wuber/Drive/Service.lua:280-311,389 (DR.InviteMissingCrew fills /invite in chat box; DR.CrewRefusalButtons on crew refusal)
# Wuber/Drive/Ready.lua:278-286 ("2 clickers to go" with Invite my crew and Find clickers)
Restart: no
