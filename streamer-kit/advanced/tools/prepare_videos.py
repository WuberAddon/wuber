"""Puts videos into the kit's videos folder the way OBS likes them: 1080p at most, H.264, as loud as your music, without the file's hidden
notes (title, author, program). The file you give it is only read. Needs ffmpeg and ffprobe (https://ffmpeg.org/) on your PATH.
SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)

  python prepare_videos.py my-video.mp4 [more ...]      writes <kit>/videos/my-video.mp4
  --out FOLDER    another folder          --loudness -14    the target in LUFS (default: the middle of your music folder, else -14)

It never replaces a file that is there already. An NVIDIA card does the work when there is one (NVENC), else the processor."""
import argparse
import json
import os
import re
import statistics
import subprocess
import sys

KIT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MUSIC = (".mp3", ".ogg", ".m4a", ".wav", ".flac")
SILENCE = -60.0


def run(*args):
    flags = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0)
    return subprocess.run(list(args), capture_output=True, text=True, encoding="utf-8", errors="replace", creationflags=flags)


def probe(path):
    r = run("ffprobe", "-v", "error", "-of", "json", "-show_streams", path)
    streams = json.loads(r.stdout or "{}").get("streams", [])
    video = [s for s in streams if s.get("codec_type") == "video" and not s.get("disposition", {}).get("attached_pic")]
    return (video[0] if video else None), any(s.get("codec_type") == "audio" for s in streams)


def loudness(path):
    """Integrated loudness in LUFS, or None without sound."""
    r = run("ffmpeg", "-hide_banner", "-nostats", "-i", path, "-vn", "-af", "ebur128=framelog=quiet", "-f", "null", "-")
    found = re.findall(r"^\s*I[:] *(-?[\d.]+|-inf) LUFS", r.stderr, re.M)
    return float(found[-1]) if found else None


def music_loudness(folder):
    tracks = [os.path.join(d, f) for d, _, fs in os.walk(folder) for f in fs if f.lower().endswith(MUSIC) and "_to_delete" not in d]
    heard = [v for v in map(loudness, sorted(tracks)) if v is not None and v > SILENCE]
    return statistics.median(heard) if heard else None


def command(src, out, video, level, target, encoder):
    """The ffmpeg command. level: the loudness of its sound, None for none (a silent sound track is left out, so the music plays on)."""
    w, h = int(video["width"]), int(video["height"])
    small = w <= 1920 and h <= 1080 and video.get("codec_name") == "h264" and video.get("pix_fmt") == "yuv420p"
    cmd = ["ffmpeg", "-v", "error", "-n", "-i", src, "-map", "0:v:0", "-map_metadata", "-1", "-map_chapters", "-1"]
    if small:
        cmd += ["-c:v", "copy"]
    else:
        cmd += ["-vf", "scale=1920:1080:force_original_aspect_ratio=decrease:force_divisible_by=2:flags=lanczos,format=yuv420p"]
        cmd += (["-c:v", "h264_nvenc", "-preset", "p6", "-rc", "vbr", "-cq", "21", "-b:v", "0", "-maxrate", "16M", "-bufsize", "32M"]
                if encoder == "h264_nvenc" else ["-c:v", "libx264", "-preset", "slow", "-crf", "19"])
    if level is not None and level > SILENCE:
        cmd += ["-map", "0:a:0", "-af", "volume=%.2fdB,alimiter=limit=0.89:level=false" % (target - level), "-c:a", "aac", "-b:a", "192k", "-ar", "48000"]
    return cmd + ["-movflags", "+faststart", "-f", "mp4", out]


def main(argv=None):
    ap = argparse.ArgumentParser(description="Copies videos into the kit's videos folder, 1080p at most and as loud as the music.")
    ap.add_argument("videos", nargs="+")
    ap.add_argument("--out", default=os.path.join(KIT, "videos"))
    ap.add_argument("--loudness", type=float)
    a = ap.parse_args(argv)
    target = a.loudness if a.loudness is not None else music_loudness(os.path.join(KIT, "music"))
    target = -14.0 if target is None else target
    print("loudness: %.1f LUFS" % target)
    encoder = "h264_nvenc" if run("ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=s=256x256:d=0.1", "-c:v", "h264_nvenc", "-f", "null", "-").returncode == 0 else "libx264"
    os.makedirs(a.out, exist_ok=True)
    bad = 0
    for src in a.videos:
        out = os.path.join(a.out, os.path.splitext(os.path.basename(src))[0] + ".mp4")
        if os.path.exists(out):
            print("%s: is there already, left alone" % out)
            continue
        video, sound = probe(src)
        if not video:
            print("%s: no picture in this file" % src)
            bad += 1
            continue
        part = out + ".part"                              # not a video name, so OBS does not see half a file
        r = run(*command(src, part, video, loudness(src) if sound else None, target, encoder))
        if r.returncode != 0:
            print("%s: ffmpeg failed: %s" % (src, r.stderr.strip()[-300:]))
            bad += 1
            continue
        os.rename(part, out)
        print("%s: %.0f MB" % (out, os.path.getsize(out) / 1e6))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
