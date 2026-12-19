local T = ...
local test, eq = T.test, T.eq

test("pi282 mail: expired mailOwed record is pruned on MailRecord and MailList", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(2)
	local DR = c.W.Drive
	c.W.db.drive.mailOwed = {
		["testchar"] = { name = "Testchar", due = 5000, at = c.env.time() - DR.MAIL.KEEP - 10 },
	}
	eq(DR.MailRecord("Testchar"), nil, "expired record is pruned on MailRecord")
	eq(DR.MailList()["testchar"], nil, "expired record is absent from MailList")
	T.clean(w)
end)

test("pi282 mail: MailScan ignores and prunes expired mailOwed records", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(2)
	local DR = c.W.Drive
	c.W.db.drive.mailOwed = {
		["testchar"] = { name = "Testchar", due = 5000, at = c.env.time() - DR.MAIL.KEEP - 10 },
	}
	w:mail(c, { sender = "Testchar", money = 5000, subject = "Wuber" })
	w:openMailbox(c)
	w:advance(1)
	eq(DR.MailNote("Testchar"), nil, "expired record does not produce a mail note")
	T.clean(w)
end)
