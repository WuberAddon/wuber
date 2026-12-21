For: riders and drivers
Changelog: GLOW UP on other players now shows a clean capped star crown and compact halo above their nameplate instead of full body or floor effects; LIT, GLOWING, and BLAZING get progressively brighter, and SUPERNOVA collapses the five stars into one bright gold star (your own full effects while open as a driver are unchanged).
# Wuber/FX/Nameplates.lua:1422-1436 (GL.OTHERS_* brightness, star tint, monotonic halo alpha/scale/pulse, shimmer, pixel caps, collapse timing)
# Wuber/FX/Nameplates.lua:1583-1743 (GL.holderDims, GL.haloSize, GL.ensureMega, GL.finishCollapse, GL.stepCollapse, GL.startCollapse)
# Wuber/FX/Nameplates.lua:1888-1938 (GL.buildBurst skips burst/shock/flash on other players)
# Wuber/FX/Nameplates.lua:2047-2185 (GL.layout, GL.tints, GL.setTier: halo only + GL.GAP clip, GOLD/WARM/AMBER, star tint ramp, collapse on rise to tier 4)
# Wuber/FX/Nameplates.lua:2301-2459 (GL.animate, GL.still, GL.burst: shimmer ramp, mega star breathe/still, calm skips collapse, fresh halo fade-in)
# Wuber/FX/Nameplates.lua:2465-2525 (GL.release resets mega/stars/tint/halo; GL.place skips bodyY on other players)
# Wuber/FX/Nameplates.lua:2603-2700 (GL.self keeps full body/floor v4 effects unchanged)
# Wuber/Media/fx/glow_up/star_gold_shimmer.tga, star_nova_shimmer.tga, star_gold_lightup.tga, glow_halo_v4.tga (reused existing sheets)
# tests/fx/glow_up_test.lua (Goal 6 proof tests and updated other-player assertions; self v4 checks kept)
Player text: GLOW UP on other players now shows a crisp star crown with a soft halo above their nameplate instead of body or floor effects. LIT, GLOWING, and BLAZING shine brighter at each tier, and SUPERNOVA pulls the five stars together into one bright gold star. Your own full GLOW UP effects stay the same while you are open as a driver.
Restart: no
