#!/usr/bin/env python3
"""Analyze Wuber Lab layer probe runs from SavedVariables (WuberLab.lua).

Stdlib only. Uses a safe recursive-descent Lua table parser (never eval/exec).
Accepts either a WuberLab.lua file path or a WTF directory containing
Account/*/SavedVariables/WuberLab.lua.
"""

from __future__ import annotations

import math
import pathlib
import re
import sys
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional, Sequence, Tuple

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")


class LuaParseError(ValueError):
    """Raised when a SavedVariables Lua file cannot be parsed safely."""


_NUM_RE = re.compile(r"-?(?:0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)")
_NAME_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
_HEX2_RE = re.compile(r"[0-9a-fA-F]{2}")


def parse_lua(src: str) -> Dict[str, Any]:
    """Parse WoW SavedVariables Lua assignments into Python values safely."""
    if src.startswith("\ufeff"):
        src = src[1:]
    i = 0
    n = len(src)

    def fail(msg: str) -> None:
        line = src.count("\n", 0, i) + 1
        raise LuaParseError(f"{msg} at line {line}")

    def long_bracket() -> int:
        if i >= n or src[i] != "[":
            return -1
        j = i + 1
        level = 0
        while j < n and src[j] == "=":
            level += 1
            j += 1
        return level if j < n and src[j] == "[" else -1

    def read_long(level: int) -> str:
        nonlocal i
        i += level + 2
        if i < n and src[i] == "\r":
            i += 1
        if i < n and src[i] == "\n":
            i += 1
        close = "]" + ("=" * level) + "]"
        end = src.find(close, i)
        if end < 0:
            fail("unfinished long string")
        text = src[i:end]
        i = end + len(close)
        return text

    def skip() -> None:
        nonlocal i
        while True:
            while i < n and src[i].isspace():
                i += 1
            if i + 1 < n and src[i] == "-" and src[i + 1] == "-":
                i += 2
                level = long_bracket()
                if level >= 0:
                    read_long(level)
                    continue
                while i < n and src[i] != "\n":
                    i += 1
                continue
            break

    def decode_escapes(raw_bytes: bytearray) -> str:
        return raw_bytes.decode("utf-8", errors="replace")

    def read_string() -> str:
        nonlocal i
        quote = src[i]
        i += 1
        buf = bytearray()
        simple = {
            "n": 10,
            "t": 9,
            "r": 13,
            "a": 7,
            "b": 8,
            "f": 12,
            "v": 11,
            "\\": 92,
            '"': 34,
            "'": 39,
        }
        while True:
            if i >= n:
                fail("unfinished string")
            ch = src[i]
            i += 1
            if ch == quote:
                break
            if ch == "\n":
                fail("line break in string")
            if ch != "\\":
                buf.extend(ch.encode("utf-8"))
                continue
            if i >= n:
                fail("unfinished escape")
            esc = src[i]
            i += 1
            if esc in simple:
                buf.append(simple[esc])
            elif esc == "\n":
                buf.append(10)
            elif esc == "\r":
                buf.append(10)
                if i < n and src[i] == "\n":
                    i += 1
            elif esc == "x":
                hx = src[i : i + 2]
                if not _HEX2_RE.fullmatch(hx):
                    fail("bad \\x escape")
                buf.append(int(hx, 16))
                i += 2
            elif esc == "z":
                while i < n and src[i].isspace():
                    i += 1
            elif esc.isdigit():
                digits = esc
                while len(digits) < 3 and i < n and src[i].isdigit():
                    digits += src[i]
                    i += 1
                val = int(digits, 10)
                if val > 255:
                    fail("bad decimal escape")
                buf.append(val)
            else:
                fail(f"bad escape \\{esc}")
        return decode_escapes(buf)

    def read_number() -> int | float:
        nonlocal i
        m = _NUM_RE.match(src, i)
        if not m:
            fail("bad number")
        tok = m.group(0)
        i = m.end()
        if "0x" in tok or "0X" in tok:
            return int(tok, 16)
        if any(c in tok for c in (".", "e", "E")):
            return float(tok)
        return int(tok, 10)

    def read_name() -> str:
        nonlocal i
        m = _NAME_RE.match(src, i)
        if not m:
            fail("expected identifier")
        i = m.end()
        return m.group(0)

    def read_table() -> List[Any] | Dict[Any, Any]:
        nonlocal i
        i += 1  # '{'
        arr: List[Any] = []
        mapping: Dict[Any, Any] = {}
        next_idx = 1
        while True:
            skip()
            if i < n and src[i] == "}":
                i += 1
                break
            has_key = False
            key: Any = None
            if i < n and src[i] == "[" and long_bracket() < 0:
                i += 1
                skip()
                key = read_value()
                skip()
                if i >= n or src[i] != "]":
                    fail("expected ']'")
                i += 1
                skip()
                if i >= n or src[i] != "=":
                    fail("expected '='")
                i += 1
                has_key = True
            elif i < n and (src[i].isalpha() or src[i] == "_"):
                saved = i
                cand = read_name()
                skip()
                if i < n and src[i] == "=" and (i + 1 >= n or src[i + 1] != "="):
                    i += 1
                    key = cand
                    has_key = True
                else:
                    i = saved
            skip()
            val = read_value()
            if has_key:
                if key is None:
                    fail("nil table key")
                if isinstance(key, int) and not isinstance(key, bool) and key == next_idx and val is not None:
                    arr.append(val)
                    next_idx += 1
                elif val is not None:
                    mapping[key] = val
            else:
                if val is not None:
                    arr.append(val)
                next_idx += 1
            skip()
            if i < n and src[i] in (",", ";"):
                i += 1
                continue
            if i < n and src[i] == "}":
                i += 1
                break
            fail("expected ',' or '}'")

        while next_idx in mapping:
            arr.append(mapping.pop(next_idx))
            next_idx += 1
        if not mapping:
            return arr
        out: Dict[Any, Any] = {idx + 1: v for idx, v in enumerate(arr)}
        out.update(mapping)
        return out

    def read_value() -> Any:
        nonlocal i
        skip()
        if i >= n:
            fail("unexpected end of input")
        ch = src[i]
        if ch == "{":
            return read_table()
        if ch in ('"', "'"):
            return read_string()
        if ch == "[":
            level = long_bracket()
            if level >= 0:
                return read_long(level)
            fail("unexpected '['")
        if ch == "-" and src[i : i + 4] in ("-inf", "-nan"):
            i += 1
            word = read_name()
            return -math.inf if word == "inf" else math.nan
        if ch == "-" or ch == "." or ch.isdigit():
            return read_number()
        if ch.isalpha() or ch == "_":
            word = read_name()
            if word == "true":
                return True
            if word == "false":
                return False
            if word == "nil":
                return None
            if word == "inf":
                return math.inf
            if word == "nan":
                return math.nan
            fail(f"unexpected name {word!r}")
        fail(f"unexpected character {ch!r}")

    globals_out: Dict[str, Any] = {}
    while True:
        skip()
        if i >= n:
            break
        name = read_name()
        skip()
        if i >= n or src[i] != "=":
            fail(f"expected '=' after {name}")
        i += 1
        globals_out[name] = read_value()
        skip()
        if i < n and src[i] == ";":
            i += 1
    return globals_out


def find_saved_files(target: str | pathlib.Path) -> List[pathlib.Path]:
    """Return WuberLab.lua file(s) from a file path or a WTF/game directory."""
    p = pathlib.Path(target)
    if p.is_file():
        return [p]
    if not p.is_dir():
        return []
    found: List[pathlib.Path] = []
    for direct in (p / "WuberLab.lua", p / "SavedVariables" / "WuberLab.lua"):
        if direct.is_file():
            found.append(direct)
    for pat in (
        "Account/*/SavedVariables/WuberLab.lua",
        "WTF/Account/*/SavedVariables/WuberLab.lua",
        "_forever_/WTF/Account/*/SavedVariables/WuberLab.lua",
        "*/SavedVariables/WuberLab.lua",
    ):
        found.extend(sorted(p.glob(pat)))
    # Deduplicate preserving order
    unique: List[pathlib.Path] = []
    seen = set()
    for item in found:
        resolved = item.resolve()
        if resolved not in seen:
            seen.add(resolved)
            unique.append(item)
    return unique


def _account_from_path(path: pathlib.Path) -> str:
    parts = path.parts
    for idx in range(len(parts) - 2):
        if parts[idx].lower() == "account":
            return parts[idx + 1]
    return path.parent.name or "unknown"


def _as_list(val: Any) -> List[Any]:
    if isinstance(val, list):
        return val
    if isinstance(val, dict):
        items = []
        for k, v in val.items():
            try:
                ik = int(k)
            except (TypeError, ValueError):
                continue
            items.append((ik, v))
        items.sort(key=lambda pair: pair[0])
        return [v for _, v in items]
    return []


def _field_values(run: Dict[str, Any], field: str) -> List[str]:
    creatures = _as_list(run.get("creatures"))
    vals = set()
    for c in creatures:
        if isinstance(c, dict):
            v = c.get(field)
            if isinstance(v, str) and v and v != "secret":
                vals.add(v)
    return sorted(vals)


def _fmt_time(epoch: Any) -> str:
    if isinstance(epoch, (int, float)) and epoch > 0:
        return datetime.fromtimestamp(epoch, tz=timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
    return "-"


def _spot_key(run: Dict[str, Any]) -> Tuple[str, str, str]:
    map_id = str(run.get("mapId", "?"))
    zone = str(run.get("zone", "?"))
    sub = str(run.get("subzone", ""))
    return (map_id, zone, sub)


def _spot_label(key: Tuple[str, str, str]) -> str:
    map_id, zone, sub = key
    if sub and sub not in ("nil", "no such call", "secret"):
        return f"{zone} / {sub} (map {map_id})"
    return f"{zone} (map {map_id})"


def load_runs(files: Sequence[pathlib.Path]) -> List[Dict[str, Any]]:
    """Load and sort all WuberLabDB.layerProbes runs from SavedVariables files."""
    runs: List[Dict[str, Any]] = []
    for file_path in files:
        text = file_path.read_text(encoding="utf-8", errors="replace")
        data = parse_lua(text)
        db = data.get("WuberLabDB")
        if not isinstance(db, dict):
            continue
        raw_probes = _as_list(db.get("layerProbes"))
        if not raw_probes:
            continue
        account = _account_from_path(file_path)
        for entry in raw_probes:
            if not isinstance(entry, dict):
                continue
            item = dict(entry)
            item["_account"] = account
            item["_file"] = str(file_path)
            item["_zoneUids"] = _field_values(entry, "zoneUid")
            item["_serverIds"] = _field_values(entry, "serverId")
            item["_instanceIds"] = _field_values(entry, "instanceId")
            runs.append(item)
    runs.sort(key=lambda r: (float(r.get("startedAt") or 0), str(r.get("sessionId") or "")))
    return runs


def _compare_pair(a: Dict[str, Any], b: Dict[str, Any]) -> Dict[str, Any]:
    out: Dict[str, Any] = {}
    for field, key in (("zoneUid", "_zoneUids"), ("serverId", "_serverIds"), ("instanceId", "_instanceIds")):
        sa = set(a.get(key) or [])
        sb = set(b.get(key) or [])
        if not sa or not sb:
            out[field] = "NO DATA"
        elif sa == sb and len(sa) == 1:
            out[field] = "SAME"
        else:
            out[field] = "DIFFERENT"
    return out


def _summarize_pairs(pairs: List[Tuple[Dict[str, Any], Dict[str, Any]]]) -> Dict[str, Any]:
    if not pairs:
        return {"pairs": 0, "zoneUid": "NO DATA", "serverId": "NO DATA", "instanceId": "NO DATA"}
    statuses: Dict[str, List[str]] = {"zoneUid": [], "serverId": [], "instanceId": []}
    for a, b in pairs:
        cmp_res = _compare_pair(a, b)
        for field in statuses:
            statuses[field].append(cmp_res[field])
    summary: Dict[str, Any] = {"pairs": len(pairs)}
    for field, vals in statuses.items():
        if "DIFFERENT" in vals:
            summary[field] = "DIFFERENT"
        elif "SAME" in vals:
            summary[field] = "SAME"
        else:
            summary[field] = "NO DATA"
    return summary


def _phase_summary(runs: Sequence[Dict[str, Any]]) -> List[str]:
    counts: Dict[str, int] = {}
    for r in runs:
        grp = r.get("group")
        if not isinstance(grp, list):
            continue
        for member in grp:
            if not isinstance(member, dict):
                continue
            reason = member.get("phaseReason")
            rname = member.get("phaseReasonName")
            label = f"{reason}({rname})" if rname else str(reason)
            counts[label] = counts.get(label, 0) + 1
    return [f"{k} x{counts[k]}" for k in sorted(counts)]


def analyze_runs(runs: Sequence[Dict[str, Any]]) -> Dict[str, Any]:
    """Compute cross-session layer probe comparisons grouped by spot/zone."""
    by_spot: Dict[Tuple[str, str, str], List[Dict[str, Any]]] = {}
    for r in runs:
        by_spot.setdefault(_spot_key(r), []).append(r)

    spots: List[Dict[str, Any]] = []
    any_zone_same = False
    any_zone_diff = False
    any_server_same = False
    any_server_diff = False
    single_same = 0
    single_diff = 0
    within_statuses: List[str] = []
    reload_statuses: List[str] = []
    relog_statuses: List[str] = []
    group_statuses: List[str] = []

    for key in sorted(by_spot.keys()):
        group = sorted(
            by_spot[key],
            key=lambda r: (float(r.get("startedAt") or 0), str(r.get("sessionId") or "")),
        )
        within_login: List[Tuple[Dict[str, Any], Dict[str, Any]]] = []
        across_reload: List[Tuple[Dict[str, Any], Dict[str, Any]]] = []
        across_relog: List[Tuple[Dict[str, Any], Dict[str, Any]]] = []
        across_group: List[Tuple[Dict[str, Any], Dict[str, Any]]] = []

        for idx in range(len(group)):
            for jdx in range(idx + 1, len(group)):
                a, b = group[idx], group[jdx]
                same_session = bool(a.get("sessionId")) and a.get("sessionId") == b.get("sessionId")
                same_group_flag = bool(a.get("inGroup")) == bool(b.get("inGroup"))
                if same_session and same_group_flag:
                    within_login.append((a, b))
                elif not same_session:
                    b_kind = str(b.get("loginKind") or "unknown")
                    if b_kind == "reload":
                        across_reload.append((a, b))
                    elif b_kind == "login":
                        across_relog.append((a, b))
                if not same_group_flag:
                    across_group.append((a, b))

        wl = _summarize_pairs(within_login)
        rl = _summarize_pairs(across_reload)
        lg = _summarize_pairs(across_relog)
        gr = _summarize_pairs(across_group)
        within_statuses.append(wl["zoneUid"])
        reload_statuses.append(rl["zoneUid"])
        relog_statuses.append(lg["zoneUid"])
        group_statuses.append(gr["zoneUid"])

        for bucket in (wl, rl, lg, gr):
            if bucket["zoneUid"] == "SAME":
                any_zone_same = True
            elif bucket["zoneUid"] == "DIFFERENT":
                any_zone_diff = True
            if bucket["serverId"] == "SAME":
                any_server_same = True
            elif bucket["serverId"] == "DIFFERENT":
                any_server_diff = True

        # Also count single-run verdicts when checking overall proof.
        for r in group:
            v = str(r.get("verdict") or "")
            if v == "SAME":
                any_zone_same = True
                single_same += 1
            elif v == "DIFFERENT":
                any_zone_diff = True
                single_diff += 1

        spots.append(
            {
                "spot": _spot_label(key),
                "runs": len(group),
                "within_login": wl,
                "across_reload": rl,
                "across_relog": lg,
                "across_group": gr,
                "phase_reasons": _phase_summary(group),
            }
        )

    if single_diff > 0:
        overall = (
            f"DIFFERENT (INTRA-RUN: {single_diff} run(s) saw >= 2 zoneUids in one 60s window; "
            "zoneUid is not a single layer id here)"
        )
    elif "DIFFERENT" in group_statuses and "DIFFERENT" not in within_statuses and single_same > 0:
        overall = (
            "PROVEN LAYER SIGNAL (zoneUid consistent within runs/login and shifted on group join/leave)"
        )
    elif any_zone_diff:
        overall = "DIFFERENT (zoneUid varied across sessions)"
    elif any_zone_same and ("SAME" in reload_statuses or "SAME" in relog_statuses):
        overall = "SAME (consistent within login and across reload/relog; needs group layer-hop test)"
    elif any_zone_same:
        overall = "SAME (zoneUid stayed consistent within observed runs; needs cross-session data)"
    else:
        overall = "NO DATA (need >= 2 comparable non-secret creatures or paired runs)"

    return {
        "total_runs": len(runs),
        "spots": spots,
        "overall": overall,
        "zone_seen_same": any_zone_same,
        "zone_seen_diff": any_zone_diff,
        "server_seen_same": any_server_same,
        "server_seen_diff": any_server_diff,
    }


def format_report(runs: Sequence[Dict[str, Any]], analysis: Dict[str, Any]) -> str:
    """Format a plain-text report with per-run table and 5-part proof summary."""
    lines: List[str] = []
    if not runs:
        lines.append("No layer probe runs found in WuberLabDB.layerProbes.")
        return "\n".join(lines)

    lines.append("== Layer probe runs ==")
    header = (
        f"{'#':>2}  {'When (UTC)':19}  {'Acct':10}  {'Session':18}  {'Kind':7}  "
        f"{'Zone / Subzone (map)':28}  {'Grp':5}  {'N':>2}  {'zoneUid':16}  {'serverId':12}  {'Verdict'}"
    )
    lines.append(header)
    lines.append("-" * len(header))
    for idx, r in enumerate(runs, start=1):
        when = _fmt_time(r.get("startedAt"))
        acct = str(r.get("_account") or "-")[:10]
        sess = str(r.get("sessionId") or "-")[:18]
        kind = str(r.get("loginKind") or "unknown")[:7]
        spot = _spot_label(_spot_key(r))[:28]
        grp = f"y({r.get('groupSize', 0)})" if r.get("inGroup") else "solo"
        creatures = r.get("creatures") if isinstance(r.get("creatures"), list) else []
        z_str = ",".join(r.get("_zoneUids") or []) or "-"
        s_str = ",".join(r.get("_serverIds") or []) or "-"
        verdict = str(r.get("verdict") or "NO DATA")
        lines.append(
            f"{idx:>2}  {when:19}  {acct:10}  {sess:18}  {kind:7}  "
            f"{spot:28}  {grp:5}  {len(creatures):>2}  {z_str[:16]:16}  {s_str[:12]:12}  {verdict}"
        )

    lines.append("")
    lines.append("== Cross-session analysis ==")
    for sp in analysis.get("spots") or []:
        lines.append(f"Spot: {sp['spot']} ({sp['runs']} run(s))")
        for num, label, key in (
            (1, "Within one login", "within_login"),
            (2, "Across /reloads", "across_reload"),
            (3, "Across relogs", "across_relog"),
            (4, "Across group join/leave", "across_group"),
        ):
            b = sp[key]
            lines.append(
                f"  ({num}) {label:24}: {b['zoneUid']} "
                f"(pairs={b['pairs']}, serverId={b['serverId']}, instanceId={b['instanceId']})"
            )
        phases = sp.get("phase_reasons") or []
        if phases:
            lines.append(f"      Group UnitPhaseReason     : {', '.join(phases)}")

    lines.append("")
    lines.append(f"  (5) Overall proof verdict     : {analysis.get('overall', 'NO DATA')}")
    return "\n".join(lines)


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    if len(args) != 1 or args[0] in ("-h", "--help"):
        print("Usage: python lab/tools/layer_probe_analyze.py <WuberLab.lua | WTF directory>")
        return 0 if args and args[0] in ("-h", "--help") else 2
    files = find_saved_files(args[0])
    if not files:
        print(f"No WuberLab.lua files found under: {args[0]}")
        return 1
    runs = load_runs(files)
    analysis = analyze_runs(runs)
    print(format_report(runs, analysis))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
