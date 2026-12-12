For: drivers
Changelog: Customers who left the group or declined an invitation before their summon within the last 30 minutes now appear as leads for you to invite manually when they ask again, instead of being invited automatically.
Player text: **Recent early leavers** who left your group or declined an invitation before their summon within the last 30 minutes now appear as leads for you to invite manually when they ask again, instead of triggering another automatic invite.
Restart: no
# Proof: Wuber/Drive/Queue.lua:186-194,208,220,454-464,914,932-936 (DR.LEFT_EARLY_KEEP = 1800s = 30m; non-manual requests from DR.leftEarly entries stay leads without clearing DR.leftEarly on lead creation, while manual invites queue/invite and clear DR.leftEarly)
