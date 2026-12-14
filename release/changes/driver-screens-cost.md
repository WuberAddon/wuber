For: drivers
Changelog: On a busy evening the Drive tab and the small driver bar take less of your computer's time: your settings are looked up once for each redraw, not hundreds of times a second.
# Wuber/Drive/Core.lua:413 (DR.CharOnce: the settings made sane once for a pass that only reads them) and Wuber/Theme/Tokens.lua:419 (a text's letter-width sum is kept)
# Proof: tests/speed/drive_cost_test.lua
Player text: A busy driver's Drive tab and small driver bar take less of your computer's time.
Restart: no
