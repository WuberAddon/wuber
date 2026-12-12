For: clickers
Changelog: Players who pressed "I can click" get a quiet toast when a Warlock asks for clickers, with a button to offer.
Player text: Clickers who said they can click hear when a Warlock needs a clicker.
# Wuber/UI/Clickers.lua:644-685 (maybeAskToast: quiet "ask" toast with [Click to help] button, only while Clickers.IsAvailable() is true, max 1 in 10 min and 3 per hour saved in W.db.clicker.toastAt, never in combat, an instance, or on a ride)
Restart: no
