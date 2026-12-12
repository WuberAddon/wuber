For: drivers
Changelog: Drivers can issue a ride coupon to any customer (including someone who has not ridden with you yet) from the Customers page or a queue row's Options menu. Coupons are saved locally on your account across your Warlock and Mage characters and never sent to other players. When a coupon holder asks for a summon or portal, Wuber waives the fare, shows a Coupon available badge and notice, and automatically marks the ride paid when they arrive without asking for gold.
# Wuber/Drive/Raincheck.lua:689-838 (WuberDB.coupons account-wide local store, pure DR.CouponDecide, DR.IssueCoupon/RedeemCoupon/CancelCoupon, DRIVE_STATE summon/portal zeroDue + autoRedeem on arrival with 0 copper PAID)
# Wuber/Drive/Book.lua:719-739 (DR.Customers includes players holding an available coupon even with 0 rides)
# Wuber/UI/Driver/Customers.lua:78-221,341-360,391-402,800-835,905-985,1175-1265 (Customers new-name Issue coupon card, Note sheet & unfolded side pane Issue/Redeem/Cancel controls, row Options menu Issue/Redeem item, quiet COUPON toast)
# Wuber/UI/Driver/Rows.lua:640-653,738-769,995,1171 (lazy r.coupon chip showing Coupon available / Coupon redeemed)
Player text: Drivers can issue a ride coupon to any player from the Customers page or a queue row's Options menu; coupons are saved locally on your account, waive the fare when they next request a summon or portal, and automatically mark the ride paid on arrival.
# Wuber/Drive/Raincheck.lua:689-838 and Wuber/UI/Driver/Customers.lua:78-221
Restart: no
