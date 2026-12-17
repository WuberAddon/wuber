' Wuber Streamer Kit: skip to the next music track. Point a Stream Deck "System > Open" button at this file.
Set fso = CreateObject("Scripting.FileSystemObject")
p = fso.GetParentFolderName(fso.GetParentFolderName(fso.GetParentFolderName(WScript.ScriptFullName))) & "\overlay\music-skip.js"
Set f = fso.CreateTextFile(p, True)
f.WriteLine "window.WUBER_SKIP = """ & CStr(Timer) & CStr(Rnd) & """;"
f.Close
