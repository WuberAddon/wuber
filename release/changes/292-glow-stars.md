For: riders and drivers
Changelog: GLOW UP on other players now shows a clean capped star crown and compact halo above their nameplate instead of full body or floor effects; LIT, GLOWING, and BLAZING get progressively brighter, and SUPERNOVA collapses the five stars into one bright gold star (your own full effects while open as a driver are unchanged).
# Wuber/FX/Nameplates.lua:1422-1434 (GL.OTHERS_* brightness, halo alpha/scale/pulse, shimmer, pixel caps, collapse timing)
# Wuber/FX/Nameplates.lua:1578-1741 (GL.holderDims, GL.haloSize, GL.ensureMega, GL.finishCollapse, GL.stepCollapse, GL.startCollapse)
# Wuber/FX/Nameplates.lua:1883-1934 (GL.buildBurst skips burst/shock/flash on other players)
# Wuber/FX/Nameplates.lua:2042-2175 (GL.layout, GL.tints, GL.setTier: halo only + GL.GAP clip, GOLD/WARM/AMBER, collapse on rise to tier 4)
# Wuber/FX/Nameplates.lua:2292-2449 (GL.animate, GL.still, GL.burst: shimmer ramp, mega star breathe/still, calm skips collapse)
# Wuber/FX/Nameplates.lua:2451-2510 (GL.release resets mega/stars/halo; GL.place skips bodyY on other players)
# Wuber/FX/Nameplates.lua:2387-2449 (GL.self keeps full body/floor v4 effects unchanged)
# Wuber/Media/fx/glow_up/star_gold_shimmer.tga, star_nova_shimmer.tga, star_gold_lightup.tga, glow_halo_v4.tga (reused existing sheets)
# tests/fx/glow_up_test.lua (Goal 6 proof tests and updated other-player assertions; self v4 checks kept)
Player text: GLOW UP on other players now shows a crisp star crown with a soft halo above their nameplate instead of body or floor effects. LIT, GLOWING, and BLAZING shine brighter at each tier, and SUPERNOVA pulls the five stars together into one bright gold star. Your own full GLOW UP effects stay the same while you are open as a driver.
Restart: no
