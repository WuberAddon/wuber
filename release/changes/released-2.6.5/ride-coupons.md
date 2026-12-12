For: drivers
Changelog: Drivers can issue a ride coupon to any customer (including someone who has not ridden with you yet) from the Customers page or a queue row's Options menu. Coupons are saved locally on your account for your Warlocks and never sent to other players. When a coupon holder asks for a summon, Wuber waives the fare, shows a Coupon available badge and notice, and automatically marks the ride paid when they arrive without asking for gold.
# Wuber/Drive/Raincheck.lua:689-905 (WuberDB.coupons account-wide local store, pure DR.CouponDecide, DR.IssueCoupon/RedeemCoupon/CancelCoupon, DRIVE_STATE summon zeroDue + autoRedeem on arrival with 0 copper PAID)
# Wuber/Drive/Net.lua:426,439,459,615 (preserve 0 fare for Wuber app riders holding a coupon)
# Wuber/Drive/Core.lua:1312 (SNAP persists coupon, couponReqId, couponNotified, couponPaid across /reload)
# Wuber/Drive/Book.lua:719-739 (DR.Customers includes players holding an available coupon even with 0 rides)
# Wuber/UI/Driver/Customers.lua:78-221,377-405,867-912,985-1065,1240-1365 (Customers new-name Issue coupon card, Note sheet & unfolded side pane Issue/Redeem/Cancel controls, row Options menu Issue/Redeem item, quiet COUPON toast)
# Wuber/UI/Driver/Rows.lua:640-653,738-769,995,1171 (lazy r.coupon chip showing Coupon available / Coupon redeemed)
Player text: Drivers can issue a ride coupon to any player from the Customers page or a queue row's Options menu; coupons are saved locally on your account for your Warlocks, waive the fare when they next request a summon, and automatically mark the ride paid on arrival.
# Wuber/Drive/Raincheck.lua:689-905 and Wuber/UI/Driver/Customers.lua:78-221
Restart: no
