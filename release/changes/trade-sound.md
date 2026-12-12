For: drivers
Changelog: A sound plays once per trade when a customer's payment is ready to accept on the big button, following your Wuber sound settings.
Player text: **A payment-ready sound** plays once per trade when a customer's gold is ready to accept on the big button, following your Wuber sound settings.
Restart: no
# Proof: W.SOUND.trade (39516, fallback 891) and W.Sound channel/mute handling at Wuber/Core/Runtime.lua:394-417
# Proof: ready trade and quoted-price / 10s floor threshold at Wuber/Drive/Plan.lua:143,151-160
# Proof: once-per-trade playback when the big button shows the ready trade (respecting driverSounds ~= "off") at Wuber/Drive/Button.lua:681-690
