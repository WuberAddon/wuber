For: drivers
Changelog: Drivers can now block or unblock a player directly from their record in the Customers list, and blocked customers show a Blocked tag.
Player text: **Customers list:** block or unblock a player directly from their customer record using the reason dialog, and see at a glance when a customer is marked **Blocked**.
# Proof: Block/Unblock pill and Blocked badge on folded Note sheet (Wuber/UI/Driver/Customers.lua:625-666), unfolded Customers side pane (Wuber/UI/Driver/Customers.lua:697-804), and Customers list rows (Wuber/UI/Driver/Customers.lua:995-1009); openBlockDialog reuses D.ShowSheet("menu", ...) + menu.pick("block") -> D.RowAction("block") -> DR.Blacklist (Wuber/UI/Driver/Customers.lua:525-547); Unblock calls DR.Unblock -> DR.Unblacklist (Wuber/UI/Driver/Customers.lua:549-561).
Restart: no
