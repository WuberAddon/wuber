For: drivers
Changelog: Wuber now keeps the ratings riders give you; Earnings shows your average, for example 4.8 from 32 rides.
Player text: **Earnings** now shows your average rating and ride count (for example, 4.8 from 32 rides) once you have at least 3 ratings.
# Wuber/Drive/Log.lua:199-238 (DR.LogRating, DR.RatingSummary)
# Wuber/Drive/Net.lua:669 (onRating calls DR.LogRating)
# Wuber/UI/Driver/Earnings.lua:847-855 (shows "%.1f from %d rides" when count >= 3)
Restart: no
