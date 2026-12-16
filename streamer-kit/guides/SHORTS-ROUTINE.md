# Shorts routine: 20 to 40 second clips from each stream

You press the keys and post. Nothing here uploads anything for you.

## 1. Before the stream (2 minutes)

1. In OBS, start the **replay buffer** (the Start Replay Buffer button under Start Recording, or your BUFFER key). Set how long it keeps in Settings, Output, Replay Buffer: 60 seconds is enough for 40 second clips and makes smaller files; 300 seconds keeps the last five minutes.
2. Make sure the scene is **Wuber - Live** with the masks on. Clips are cut from the same picture viewers see, so the masks are already in them.

## 2. During the stream: grab a moment

- Right after a good moment (within about 10 seconds), press **Save replay clip** (your CLIP key). Do not use a keyboard hotkey for it: a hotkey is typed into the game if the game has focus. If you ever do set one, use a combination the game never uses, such as Ctrl+Alt+F10.
- OBS writes the file into the folder set under Settings, Output, Recording Path.
- Say "clip" in chat or note the time; nothing else is needed.

## 3. Three clip ideas

| Clip | What the 20 to 40 seconds show | Where it starts and ends |
|---|---|---|
| **A summon in 40 seconds** | Open the Wuber list, press Book, the Warlock's portal, click it, land, pay in the trade window | From the Book press to the player standing at the destination |
| **A Warlock's gold per hour** | The driver's earnings after a run of summons | The earnings number appearing, plus the last summon or two |
| **The big button** | The Warlock's one big button walking through each step | One full pass from "someone booked you" to "paid" |

Use real moments from a stream. Do not fake a booking.

## 4. Cut it to 20 to 40 seconds

OBS cannot trim. Use any editor you like (Windows Clipchamp, the Photos app's video editor, Shotcut), or ffmpeg if you have it installed:

~~~
ffmpeg -ss 00:00:12 -to 00:00:44 -i "Replay.mkv" -c copy "clip-1.mp4"
~~~

(`-ss` and `-to` are start and end. `-c copy` makes no new quality loss but cuts on the nearest keyframe; if it starts a little early, trim in an editor.)

YouTube counts a video as a Short only if it is **vertical or square**. For a 9:16 version centred on the action (change 650 to the x position where the action starts):

~~~
ffmpeg -ss 00:00:12 -to 00:00:44 -i "Replay.mkv" -vf "crop=ih*9/16:ih:650:0,scale=1080:1920" -c:a aac "clip-1-vertical.mp4"
~~~

A vertical crop can cut off a mask or show an uncovered corner, so always do step 5 on the finished file.

## 5. Privacy check on EVERY clip before it goes anywhere

1. Watch the finished clip once at full speed, then again paused every few seconds. Look at: chat, whispers, trade window, friends list, mail, names over heads, party and target frames, the mouse tooltip.
2. If any other player's name or message is readable even for one frame: do not post it. Cut those seconds out, crop them away, or drop the clip.
3. Check the sound. The scene carries game audio and your mic only, so no other voices should be in it. Listen anyway.

## 6. The upload

Title (under 100 characters), then the description:

~~~
<one line saying what you see: "A Warlock summon, booked and paid in 40 seconds">
Get Wuber on CurseForge: https://www.curseforge.com/wow/addons/wuber
#Shorts #WoWForever #Warlock
~~~

- Put the same CurseForge link in the pinned comment.
- Keep the words players search for in the title: Warlock summon, WoW Forever, Wuber.
- One or two clips per stream is plenty. Post them on the day.
- Say nothing about price and add no other link.
