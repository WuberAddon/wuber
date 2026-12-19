#!/usr/bin/env python3
"""Capture crisp screenshots and short looping GIFs of all 9 Living Themes
from a local HTML mock-up page (path given as the first argument).
The images are mock-ups, not shots of the addon in the fake or real game.

Usage: python tools/capture_skin_previews.py <preview.html>

Outputs under docs/living-themes-previews/:
  - <skin_id>.png           (9 individual crisp skin screenshots)
  - <skin_id>.gif           (9 short looping animated GIFs)
  - all_skins_grid.png      (3x3 overview contact sheet)
  - living_themes_showcase.gif (animated 3x3 overview)
"""
import io
import os
import sys
import time

from PIL import Image
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "..", "docs", "living-themes-previews")
PREVIEW_HTML = None  # set in main() from sys.argv[1]

SKIN_IDS = [
    "arcane_plasma",
    "fel_fire",
    "liquid_gold",
    "molten",
    "frost",
    "shadow",
    "daylight_deluxe",
    "midnight_neon",
    "colorblind_safe",
]


def _save_gif(frames_pil, out_path, duration_ms=110, max_w=None):
    frames = []
    for im in frames_pil:
        f = im.convert("RGB")
        if max_w and f.width > max_w:
            nh = max(1, int(round(f.height * (max_w / float(f.width)))))
            f = f.resize((max_w, nh), Image.LANCZOS)
        frames.append(f.quantize(colors=128, method=Image.Quantize.FASTOCTREE))
    frames[0].save(
        out_path,
        save_all=True,
        append_images=frames[1:],
        duration=duration_ms,
        loop=0,
        optimize=True,
    )


def main():
    global PREVIEW_HTML
    if len(sys.argv) < 2 or not os.path.isfile(sys.argv[1]):
        print("usage: python tools/capture_skin_previews.py <preview.html>")
        return 2
    PREVIEW_HTML = "file:///" + os.path.abspath(sys.argv[1]).replace(os.sep, "/")
    os.makedirs(OUT_DIR, exist_ok=True)
    frame_count = 14
    step_ms = 90

    with sync_playwright() as p:
        browser = p.chromium.launch()
        # Use a tall viewport so we can capture the entire 3x3 grid without full_page tiling overhead
        page = browser.new_page(viewport={"width": 1220, "height": 2450}, device_scale_factor=1)
        page.goto(PREVIEW_HTML, wait_until="load")
        # Let CSS animations + particle canvases settle into lively motion
        page.wait_for_timeout(700)

        # Ensure high particle intensity so previews read clearly, and disable auto-cycle
        # so our explicit Paid Burst capture stays deterministic and in sync.
        page.evaluate("""() => {
            var ac = document.getElementById('autoCycleToggle');
            if (ac && ac.checked) { ac.click(); }
            var sel = document.querySelector('[data-intensity="high"]');
            if (sel) { sel.click(); }
        }""")
        # Wait for count-up numbers (1g 20s / 18 / 4g 50s / 3 drivers open now) to settle
        page.wait_for_timeout(1200)

        # Locate each skin-wrap bounding box
        boxes = {}
        for sid in SKIN_IDS:
            phone = page.locator(f'.phone[data-skin-id="{sid}"]')
            wrap = phone.locator("xpath=..")
            bb = wrap.bounding_box()
            assert bb, f"Could not find skin wrap for {sid}"
            boxes[sid] = (
                int(round(bb["x"])),
                int(round(bb["y"])),
                int(round(bb["x"] + bb["width"])),
                int(round(bb["y"] + bb["height"])),
            )

        # Capture 3x3 overview bounds
        min_x = min(b[0] for b in boxes.values()) - 12
        min_y = min(b[1] for b in boxes.values()) - 12
        max_x = max(b[2] for b in boxes.values()) + 12
        max_y = max(b[3] for b in boxes.values()) + 12
        grid_box = (max(0, min_x), max(0, min_y), max_x, max_y)

        # Keep the Paid Burst (coin burst) actively playing during capture via a
        # temporary interval (since each burst runs <= 1.45s and screenshots run asynchronously).
        page.evaluate("""() => {
            var btn = document.getElementById('btnPaidBurst');
            if (btn) {
                btn.click();
                window.__wuberBurstIv = setInterval(function () { btn.click(); }, 750);
            }
        }""")
        burst_t0 = time.monotonic()
        page.wait_for_timeout(320)

        # Capture sequence of clipped 3x3 grid frames so all 9 GIFs stay in sync
        gx0, gy0, gx1, gy1 = grid_box
        clip = {"x": gx0, "y": gy0, "width": gx1 - gx0, "height": gy1 - gy0}
        skin_frames = {sid: [] for sid in SKIN_IDS}
        grid_frames = []
        frame_elapsed_ms = []

        for idx in range(frame_count):
            frame_elapsed_ms.append((time.monotonic() - burst_t0) * 1000.0)
            png_bytes = page.screenshot(type="png", full_page=False, clip=clip)
            grid_crop = Image.open(io.BytesIO(png_bytes)).convert("RGB")
            grid_frames.append(grid_crop)

            for sid in SKIN_IDS:
                x0, y0, x1, y1 = boxes[sid]
                crop = grid_crop.crop((x0 - gx0, y0 - gy0, min(x1 - gx0, grid_crop.width), min(y1 - gy0, grid_crop.height)))
                skin_frames[sid].append(crop)

            if idx < frame_count - 1:
                page.wait_for_timeout(step_ms)

        page.evaluate("""() => {
            if (window.__wuberBurstIv) { clearInterval(window.__wuberBurstIv); }
        }""")
        browser.close()

    # Save crisp PNGs from the peak active coin-burst frame (frame 0 at ~320ms after trigger)
    still_idx = 0
    print(f"selected still frame {still_idx}/{frame_count - 1} at {frame_elapsed_ms[still_idx]:.0f}ms after Paid Burst trigger")
    grid_png = os.path.join(OUT_DIR, "all_skins_grid.png")
    grid_frames[still_idx].save(grid_png, "PNG")
    print(f"wrote {grid_png} ({grid_frames[still_idx].size[0]}x{grid_frames[still_idx].size[1]}, {os.path.getsize(grid_png)} bytes)")

    # Save animated 3x3 showcase GIF (scaled neatly for PR body)
    showcase_gif = os.path.join(OUT_DIR, "living_themes_showcase.gif")
    _save_gif(grid_frames, showcase_gif, duration_ms=110, max_w=780)
    print(f"wrote {showcase_gif} ({os.path.getsize(showcase_gif)} bytes)")

    # Save individual PNG + short GIF for each skin
    for sid in SKIN_IDS:
        png_path = os.path.join(OUT_DIR, f"{sid}.png")
        skin_frames[sid][still_idx].save(png_path, "PNG")
        gif_path = os.path.join(OUT_DIR, f"{sid}.gif")
        _save_gif(skin_frames[sid], gif_path, duration_ms=110, max_w=300)
        print(f"wrote {sid}.png ({os.path.getsize(png_path)}B) + {sid}.gif ({os.path.getsize(gif_path)}B)")

    return 0


if __name__ == "__main__":
    sys.exit(main())
