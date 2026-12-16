' SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)
' toggle-popups.vbs - pause or resume the pop-ups of THIS KIT (chat-popup-test.ps1). Runs with no window, so it never
' takes the focus from the game (a console window would, and the stream's auto-protect would cut to AFK).
' Stream Deck: an "Open" action on this file. It only rewrites popups-paused.txt next to it ("paused" or "on"). It types nothing, deletes nothing.
Dim fso, f, dir, state, ts
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
f = dir & "\popups-paused.txt"
state = "on"
If fso.FileExists(f) Then
  Set ts = fso.OpenTextFile(f, 1)
  If Not ts.AtEndOfStream Then state = LCase(Trim(ts.ReadLine()))
  ts.Close
End If
If state = "paused" Then state = "on" Else state = "paused"
Set ts = fso.CreateTextFile(f, True)
ts.WriteLine state
ts.Close
