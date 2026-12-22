#!/usr/bin/env python3
"""Unit tests for lab/tools/layer_probe_analyze.py."""

from __future__ import annotations

import pathlib
import sys
import tempfile
import unittest

TOOLS_DIR = pathlib.Path(__file__).resolve().parents[1]
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import layer_probe_analyze as lpa  # noqa: E402


class ParseLuaTests(unittest.TestCase):
    def test_parses_tables_comments_escapes_and_scalars(self) -> None:
        src = """
        -- top comment
        --[[ block
             comment ]]
        WuberLabDB = {
            ["v"] = 1,
            layerProbes = {
                {
                    sessionId = "s1-100",
                    inGroup = false,
                    duration = 60.5,
                    hexVal = 0x1A,
                    note = "line1\\nline2\\t\\x41\\066",
                    longStr = [=[hello "world"]=],
                    missing = nil,
                    empty = {},
                    [1] = "first",
                },
            };
        }
        """
        data = lpa.parse_lua(src)
        db = data["WuberLabDB"]
        self.assertEqual(db["v"], 1)
        run = db["layerProbes"][0]
        self.assertEqual(run["sessionId"], "s1-100")
        self.assertIs(run["inGroup"], False)
        self.assertEqual(run["duration"], 60.5)
        self.assertEqual(run["hexVal"], 26)
        self.assertEqual(run["note"], "line1\nline2\tAB")
        self.assertEqual(run["longStr"], 'hello "world"')
        self.assertEqual(run["empty"], [])
        self.assertEqual(run[1], "first")
        self.assertNotIn("missing", run)

    def test_rejects_arbitrary_expressions(self) -> None:
        with self.assertRaises(lpa.LuaParseError):
            lpa.parse_lua("WuberLabDB = os.execute('echo hi')")

    def test_strips_utf8_bom(self) -> None:
        data = lpa.parse_lua("\ufeffWuberLabDB = { v = 1 }")
        self.assertEqual(data["WuberLabDB"]["v"], 1)


def _make_run(
    session_id: str,
    login_kind: str,
    started_at: int,
    zone_uids: list[str],
    server_ids: list[str],
    instance_ids: list[str] | None = None,
    in_group: bool = False,
    group: list[dict] | None = None,
    map_id: int = 1454,
    zone: str = "Orgrimmar",
    subzone: str = "Valley of Strength",
) -> dict:
    insts = instance_ids or ["1"] * len(zone_uids)
    creatures = []
    for i, z in enumerate(zone_uids):
        sv = server_ids[i % len(server_ids)]
        ins = insts[i % len(insts)]
        creatures.append(
            {
                "guid": f"Creature-0-{sv}-{ins}-{z}-3296-{i:05d}",
                "zoneUid": z,
                "serverId": sv,
                "instanceId": ins,
                "npcId": "3296",
                "spawnUid": f"{i:05d}",
            }
        )
    distinct_z = set(zone_uids)
    if len(creatures) < 2:
        verdict = "NO DATA"
    elif len(distinct_z) == 1:
        verdict = "SAME"
    else:
        verdict = "DIFFERENT"
    return {
        "v": 1,
        "sessionId": session_id,
        "loginKind": login_kind,
        "startedAt": started_at,
        "endedAt": started_at + 60,
        "duration": 60,
        "mapId": map_id,
        "zone": zone,
        "subzone": subzone,
        "inGroup": in_group,
        "groupSize": 2 if in_group else 0,
        "group": group or [],
        "creatures": creatures,
        "verdict": verdict,
    }


def _to_lua(value: object) -> str:
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, str):
        esc = value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
        return f'"{esc}"'
    if isinstance(value, list):
        return "{ " + ", ".join(_to_lua(v) for v in value) + " }"
    if isinstance(value, dict):
        items = [f"[{_to_lua(k)}] = {_to_lua(v)}" for k, v in value.items()]
        return "{ " + ", ".join(items) + " }"
    raise TypeError(type(value))


class AnalyzeTests(unittest.TestCase):
    def test_find_saved_files_accepts_file_and_wtf_dir(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            sv = root / "Account" / "ACCT1" / "SavedVariables"
            sv.mkdir(parents=True)
            f = sv / "WuberLab.lua"
            f.write_text("WuberLabDB = { layerProbes = {} }", encoding="utf-8")
            self.assertEqual(lpa.find_saved_files(f), [f])
            self.assertEqual(lpa.find_saved_files(root), [f])
            self.assertEqual(lpa.find_saved_files(root / "Account" / "ACCT1"), [f])
            self.assertEqual(lpa.find_saved_files(sv), [f])

    def test_cross_session_all_consistent_same(self) -> None:
        runs = [
            _make_run("s1", "login", 1000, ["500", "500"], ["4440"], in_group=False),
            _make_run("s1", "login", 1100, ["500", "500"], ["4440"], in_group=False),
            _make_run("s2", "reload", 1200, ["500", "500"], ["4440"], in_group=False),
            _make_run(
                "s3",
                "login",
                1300,
                ["500", "500"],
                ["4440"],
                in_group=True,
                group=[{"unit": "party1", "phaseReason": 1, "phaseReasonName": "Sharding"}],
            ),
        ]
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / "WuberLab.lua"
            p.write_text("WuberLabDB = " + _to_lua({"layerProbes": runs}), encoding="utf-8")
            loaded = lpa.load_runs([p])
        analysis = lpa.analyze_runs(loaded)
        sp = analysis["spots"][0]
        self.assertEqual(sp["within_login"]["zoneUid"], "SAME")
        self.assertEqual(sp["across_reload"]["zoneUid"], "SAME")
        self.assertEqual(sp["across_relog"]["zoneUid"], "SAME")
        self.assertEqual(sp["across_group"]["zoneUid"], "SAME")
        self.assertIn("1(Sharding) x1", sp["phase_reasons"])
        self.assertTrue(analysis["overall"].startswith("SAME"))
        report = lpa.format_report(loaded, analysis)
        self.assertIn("(1) Within one login", report)
        self.assertIn("(2) Across /reloads", report)
        self.assertIn("(3) Across relogs", report)
        self.assertIn("(4) Across group join/leave", report)
        self.assertIn("(5) Overall proof verdict", report)

    def test_cross_session_detects_different_zone_and_server_ids(self) -> None:
        runs = [
            _make_run("s1", "login", 1000, ["500", "500"], ["4440"], in_group=False),
            _make_run("s2", "reload", 1100, ["500", "500"], ["4441"], in_group=False),
            _make_run("s3", "login", 1200, ["501", "501"], ["4440"], in_group=True),
        ]
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / "WuberLab.lua"
            p.write_text("WuberLabDB = " + _to_lua({"layerProbes": runs}), encoding="utf-8")
            loaded = lpa.load_runs([p])
        analysis = lpa.analyze_runs(loaded)
        sp = analysis["spots"][0]
        self.assertEqual(sp["across_reload"]["zoneUid"], "SAME")
        self.assertEqual(sp["across_reload"]["serverId"], "DIFFERENT")
        self.assertEqual(sp["across_relog"]["zoneUid"], "DIFFERENT")
        self.assertEqual(sp["across_group"]["zoneUid"], "DIFFERENT")
        self.assertTrue(analysis["overall"].startswith("PROVEN LAYER SIGNAL"))

    def test_intra_run_different_and_within_login_group_filter(self) -> None:
        runs = [
            _make_run("s1", "login", 1000, ["500", "500"], ["4440"], in_group=False),
            _make_run("s1", "login", 1070, ["500", "500"], ["4440"], in_group=False),
            _make_run("s1", "login", 1140, ["777", "777"], ["4440"], in_group=True),
        ]
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / "WuberLab.lua"
            p.write_text("WuberLabDB = " + _to_lua({"layerProbes": runs}), encoding="utf-8")
            loaded = lpa.load_runs([p])
        analysis = lpa.analyze_runs(loaded)
        sp = analysis["spots"][0]
        self.assertEqual(sp["within_login"]["zoneUid"], "SAME")
        self.assertEqual(sp["across_group"]["zoneUid"], "DIFFERENT")
        self.assertTrue(analysis["overall"].startswith("PROVEN LAYER SIGNAL"))

        intra = [_make_run("s2", "login", 2000, ["500", "501"], ["4440"], in_group=False)]
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / "WuberLab.lua"
            p.write_text("WuberLabDB = " + _to_lua({"layerProbes": intra}), encoding="utf-8")
            loaded2 = lpa.load_runs([p])
        analysis2 = lpa.analyze_runs(loaded2)
        self.assertTrue(analysis2["overall"].startswith("DIFFERENT (INTRA-RUN"))

    def test_no_data_when_single_creature_only(self) -> None:
        runs = [_make_run("s1", "login", 1000, ["500"], ["4440"])]
        with tempfile.TemporaryDirectory() as tmp:
            p = pathlib.Path(tmp) / "WuberLab.lua"
            p.write_text("WuberLabDB = " + _to_lua({"layerProbes": runs}), encoding="utf-8")
            loaded = lpa.load_runs([p])
        analysis = lpa.analyze_runs(loaded)
        self.assertTrue(analysis["overall"].startswith("NO DATA"))


if __name__ == "__main__":
    unittest.main()
