For: riders
Changelog: A driver's tooltip now says how many times you have ridden with them.
Player text: Hovering over a Wuber driver shows how many times you have ridden with them.
# Wuber/FX/Nameplates.lua:461-475 (lineFor adds "You rode with them once" / "%d times" only for Wuber drivers with W.RodeWith(key) >= 1)
# Wuber/Core/Stats.lua:169-178 (W.RodeWith reads totals.drivers[key].n, paid rides only)
Restart: no
