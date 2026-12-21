"""tools/upload-hosts.py: upload a release's own Wuber zip to the addon sites (CurseForge, Wago Addons, WoWInterface).

    python tools/upload-hosts.py --zip Wuber-<x.y.z>.zip --version <x.y.z> --changelog <file.md>
                                 [--beta] [--hosts curseforge,wago,wowi] [--dry-run] [--release-json <out.json>]

The changelog: a docs/release-notes-<x.y.z>.md file is sent from below its first "---" line (the part that file says to paste into
the CurseForge changelog box); any other file is sent whole.

It sends the zip it is given, byte for byte (the zip tools/release.sh built from the tag and the maintainer attached to the GitHub
release); it never builds one. Before anything is sent it checks the zip: every entry is under Wuber/ (nothing from lab/, tests/,
tools/, docs/, brand/, release/ or the website), Wuber/Wuber.toc says "## Version: <x.y.z>", and Wuber/LICENSE is there.

A site is SKIPPED, with one line saying why, when its token or its project id is not set, so nothing fails before the maintainer has
set a site up. Tokens come only from the environment (repository secrets in the workflow) and are never printed:
    CF_API_KEY       CurseForge     project id: "## X-Curse-Project-ID" in the zip's TOC, else CURSE_PROJECT_ID
    WAGO_API_TOKEN   Wago Addons    project id: "## X-Wago-ID" in the zip's TOC, else WAGO_PROJECT_ID
    WOWI_API_TOKEN   WoWInterface   addon id:   "## X-WoWI-ID" in the zip's TOC, else WOWI_ADDON_ID
The game version comes from "## Interface" (16001 is WoW Forever 1.60.1) and is matched against each site's own list
(CurseForge /api/game/wow/versions, Wago /api/data/game, WoWInterface compatible.json); with no exact match the site's newest
version of the same game is used, with a WARNING line.

--beta         a pre-release: CurseForge and Wago get it as "beta"; WoWInterface has no beta channel, so it is skipped there.
--dry-run      every check and every version look-up (CurseForge's only when its token is set: it needs it), then prints what each
               upload would send. Sends nothing.
--release-json writes release.json, the file WowUp reads from a GitHub release to match the zip to the game flavour (no upload).
Exit 0: every chosen site uploaded or was skipped. Exit 1: the zip failed a check, or a site refused or failed. Exit 2: bad usage.
"""
import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request
import uuid
import zipfile

ADDON = "Wuber"
HOSTS = ("curseforge", "wago", "wowi")
NAMES = {"curseforge": "CurseForge", "wago": "Wago Addons", "wowi": "WoWInterface"}
TOKEN_ENV = {"curseforge": "CF_API_KEY", "wago": "WAGO_API_TOKEN", "wowi": "WOWI_API_TOKEN"}
ID_TOC = {"curseforge": "X-Curse-Project-ID", "wago": "X-Wago-ID", "wowi": "X-WoWI-ID"}
ID_ENV = {"curseforge": "CURSE_PROJECT_ID", "wago": "WAGO_PROJECT_ID", "wowi": "WOWI_ADDON_ID"}
CF_SITE = "https://wow.curseforge.com"
WAGO_SITE = "https://addons.wago.io"
WOWI_SITE = "https://api.wowinterface.com"
# Never in the zip players get (docs/RELEASING.md, "What is NOT shipped"); checked again here on the zip that is about to be sent.
NOT_SHIPPED = ("lab", "tests", "tools", "docs", "brand", "release", "site", ".github")
# Game flavour of an Interface number, and each site's name for it (CurseForge type ids as in the BigWigs packager).
CF_TYPE = {"retail": 517, "classic": 67408, "bcc": 73246, "wrath": 73713, "cata": 77522, "mists": 79434, "forever": 88568}
WAGO_KEY = {"retail": "retail", "classic": "classic", "bcc": "bc", "wrath": "wotlk", "cata": "cata", "mists": "mop",
            "forever": "forever"}
WOWUP_FLAVOR = {"retail": "mainline", "classic": "classic", "bcc": "bcc", "wrath": "wrath", "cata": "cata", "mists": "mists",
                "forever": "forever"}
_VERSION_RE = re.compile(r"^\d+\.\d+\.\d+$")
_ID_RE = re.compile(r"^[A-Za-z0-9_-]{1,40}$")


class Refused(Exception):
    """The zip or the input failed a check: nothing is sent anywhere."""


def say(msg):
    print("upload-hosts: " + msg, flush=True)


# ---- the zip -----------------------------------------------------------------------------------------------------------

def parse_toc(text):
    """{field: value} of the "## Field: value" lines."""
    out = {}
    for line in text.splitlines():
        m = re.match(r"^##\s*([^:]+?)\s*:\s*(.*?)\s*$", line)
        if m:
            out[m.group(1)] = m.group(2)
    return out


def check_zip(path, version):
    """The TOC fields of a zip that is safe to send, or Refused with every problem found."""
    try:
        z = zipfile.ZipFile(path)
    except (OSError, zipfile.BadZipFile) as e:
        raise Refused("%s is not a readable zip (%s)" % (path, e))
    with z:
        names = z.namelist()
        problems = []
        for n in names:
            parts = n.replace("\\", "/").split("/")
            if parts[0] != ADDON or ".." in parts or n.startswith("/"):
                problems.append("entry outside %s/: %s" % (ADDON, n))
            elif len(parts) > 1 and parts[1] in NOT_SHIPPED:
                problems.append("entry that never ships: %s" % n)
        toc_name = ADDON + "/" + ADDON + ".toc"
        if toc_name not in names:
            raise Refused("; ".join(problems + ["no %s in the zip" % toc_name]))
        if ADDON + "/LICENSE" not in names:
            problems.append("no %s/LICENSE in the zip" % ADDON)
        toc = parse_toc(z.read(toc_name).decode("utf-8-sig", "replace"))
    if toc.get("Version") != version:
        problems.append("%s says ## Version %s, not %s" % (toc_name, toc.get("Version"), version))
    if not interfaces(toc):
        problems.append("%s has no usable ## Interface line" % toc_name)
    if problems:
        raise Refused("; ".join(problems))
    return toc


def interfaces(toc):
    """The Interface numbers of a TOC (one, or a comma list), as ints."""
    return [int(x) for x in re.findall(r"\d+", toc.get("Interface", "")) if len(x) >= 5]


def flavour(interface):
    """Game flavour of an Interface number (the same ranges as the BigWigs packager)."""
    major = interface // 10000
    if 16000 <= interface < 17000:
        return "forever"
    return {1: "classic", 2: "bcc", 3: "wrath", 4: "cata", 5: "mists"}.get(major, "retail")


def game_version(interface):
    """16001 -> "1.60.1", 120107 -> "12.1.7"."""
    return "%d.%d.%d" % (interface // 10000, (interface // 100) % 100, interface % 100)


_SEMVER_RE = re.compile(r"^[vV]?(\d+(?:\.\d+)*)(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?$")


def vkey(v):
    """Numeric semver sort key: 2.9.10 > 2.9.10-rc1 > 2.9.9, 2.10.0 > 2.9.12."""
    s = str(v).strip()
    m = _SEMVER_RE.match(s)
    if not m:
        return (tuple(int(x) for x in re.findall(r"\d+", s)), 1, ())
    nums = tuple(int(x) for x in m.group(1).split("."))
    pre = m.group(2)
    if not pre:
        return (nums, 1, ())
    pre_key = tuple(
        tuple((0, int(t)) if t.isdigit() else (1, t.lower()) for t in re.findall(r"\d+|[A-Za-z]+", seg))
        for seg in pre.split(".")
    )
    return (nums, 0, pre_key)


# ---- HTTP (one function, so the tests can replace it) --------------------------------------------------------------

def request(method, url, headers=None, body=None, timeout=120):
    """(status, body bytes). Never raises for an HTTP status; a network failure raises OSError."""
    req = urllib.request.Request(url, data=body, method=method, headers=dict(headers or {}, **{"User-Agent": "wuber-upload"}))
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()


def get_json(url, headers=None):
    status, data = request("GET", url, headers)
    if status != 200:
        raise OSError("GET %s: HTTP %s" % (url, status))
    return json.loads(data.decode("utf-8"))


def multipart(fields, file_field, file_path):
    """(content type, body) of a multipart/form-data request with text fields and one zip file."""
    b = "----wuber" + uuid.uuid4().hex
    out = []
    for k, v in fields:
        out.append(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n" % (b, k)).encode() + v.encode("utf-8") + b"\r\n")
    with open(file_path, "rb") as f:
        data = f.read()
    out.append(("--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"%s\"\r\nContent-Type: application/zip\r\n\r\n"
                % (b, file_field, os.path.basename(file_path))).encode() + data + b"\r\n")
    out.append(("--%s--\r\n" % b).encode())
    return "multipart/form-data; boundary=" + b, b"".join(out)


# ---- each site's game version -----------------------------------------------------------------------------------------

def pick(wanted, available, site):
    """wanted if the site lists it, else the site's newest version (WARNING line); None if the site lists none."""
    if wanted in available:
        return wanted
    if not available:
        return None
    best = max(available, key=vkey)
    say("WARNING: %s lists no game version %s; using its newest one for this game, %s" % (site, wanted, best))
    return best


def curseforge_versions(token, ifaces):
    """[CurseForge game version ids] for the Interface numbers."""
    data = get_json(CF_SITE + "/api/game/wow/versions", {"X-Api-Token": token})
    ids, names = [], []
    for i in ifaces:
        t = CF_TYPE[flavour(i)]
        of_type = {v["name"]: v["id"] for v in data if v.get("gameVersionTypeID") == t}
        name = pick(game_version(i), list(of_type), "CurseForge")
        if name and of_type[name] not in ids:
            ids.append(of_type[name])
            names.append(name)
    return ids, names


def wago_patches(ifaces):
    """{"supported_<game>_patches": [...]} for the Interface numbers."""
    patches = get_json(WAGO_SITE + "/api/data/game").get("patches", {})
    out = {}
    for i in ifaces:
        key = WAGO_KEY[flavour(i)]
        v = pick(game_version(i), patches.get(key, []), "Wago Addons")
        if v:
            out.setdefault("supported_%s_patches" % key, [])
            if v not in out["supported_%s_patches" % key]:
                out["supported_%s_patches" % key].append(v)
    return out


def wowi_compatible(ifaces):
    """[WoWInterface compatible ids] for the Interface numbers (matched on the interface number, then on the version)."""
    data = get_json(WOWI_SITE + "/addons/compatible.json")
    out = []
    for i in ifaces:
        exact = [e["id"] for e in data if str(e.get("interface")) == str(i)] or \
                [e["id"] for e in data if e.get("id") == game_version(i)]
        if not exact:
            say("WARNING: WoWInterface lists no game version for Interface %d" % i)
            continue
        if exact[0] not in out:
            out.append(exact[0])
    return out


# ---- the uploads ------------------------------------------------------------------------------------------------------

def upload(site, url, headers, fields, file_field, zip_path, dry_run, ok_codes):
    shown = ", ".join("%s=%s" % (k, (v if k not in ("changelog", "metadata") else _short(v))) for k, v in fields)
    if dry_run:
        say("%s: DRY RUN, would POST %s with %s and %s=%s" % (site, url, shown, file_field, os.path.basename(zip_path)))
        return True
    ctype, body = multipart(fields, file_field, zip_path)
    status, data = request("POST", url, dict(headers, **{"Content-Type": ctype}), body, timeout=300)
    if status in ok_codes:
        say("%s: uploaded (HTTP %s)" % (site, status))
        return True
    say("%s: FAILED, HTTP %s: %s" % (site, status, data.decode("utf-8", "replace")[:500]))
    return False


def _short(v):
    v = v.replace("\n", " ")
    return v if len(v) <= 160 else v[:157] + "..."


def project_id(host, toc, env):
    v = (toc.get(ID_TOC[host]) or env.get(ID_ENV[host]) or "").strip()
    if v and not _ID_RE.match(v):
        raise Refused("%s project id %r is not a plain id" % (NAMES[host], v))
    return v


def run_host(host, toc, version, changelog, beta, dry_run, env):
    """True when uploaded or skipped, False when it failed."""
    site = NAMES[host]
    token = env.get(TOKEN_ENV[host], "").strip()
    pid = project_id(host, toc, env)
    if not pid:
        say("%s: skipped (no ## %s in the TOC and no %s)" % (site, ID_TOC[host], ID_ENV[host]))
        return True
    if not token and not (dry_run and host != "curseforge"):
        say("%s: skipped (the secret %s is not set)" % (site, TOKEN_ENV[host]))
        return True
    if host == "wowi" and beta:
        say("%s: skipped (a pre-release: WoWInterface has no beta channel)" % site)
        return True
    ifaces = interfaces(toc)
    label = "%s %s" % (ADDON, version)
    zip_path = env["_zip"]
    try:
        if host == "curseforge":
            ids, names = curseforge_versions(token, ifaces)
            if not ids:
                say("%s: FAILED, no game version found for Interface %s" % (site, toc.get("Interface")))
                return False
            meta = {"displayName": label, "gameVersions": ids, "releaseType": "beta" if beta else "release",
                    "changelog": changelog, "changelogType": "markdown"}
            say("%s: project %s, game versions %s" % (site, pid, ", ".join(names)))
            return upload(site, "%s/api/projects/%s/upload-file" % (CF_SITE, pid), {"X-Api-Token": token},
                          [("metadata", json.dumps(meta))], "file", zip_path, dry_run, (200,))
        if host == "wago":
            patches = wago_patches(ifaces)
            if not patches:
                say("%s: FAILED, no game version found for Interface %s" % (site, toc.get("Interface")))
                return False
            meta = dict(patches, label=label, stability="beta" if beta else "stable", changelog=changelog)
            say("%s: project %s, %s" % (site, pid, json.dumps(patches)))
            return upload(site, "%s/api/projects/%s/version" % (WAGO_SITE, pid),
                          {"Authorization": "Bearer " + token, "Accept": "application/json"},
                          [("metadata", json.dumps(meta))], "file", zip_path, dry_run, (200, 201))
        compat = wowi_compatible(ifaces)
        if not compat:
            say("%s: FAILED, no game version found for Interface %s" % (site, toc.get("Interface")))
            return False
        say("%s: addon %s, compatible %s" % (site, pid, ",".join(compat)))
        return upload(site, WOWI_SITE + "/addons/update", {"x-api-token": token},
                      [("id", pid), ("version", version), ("compatible", ",".join(compat)), ("changelog", changelog)],
                      "updatefile", zip_path, dry_run, (200, 202))
    except (OSError, ValueError, KeyError) as e:
        say("%s: FAILED, %s" % (site, e))
        return False


def changelog_text(text):
    """The text to send: a docs/release-notes-<x.y.z>.md file says "Paste everything below the line" above a --- line, so only
    what is below that first --- line is sent; any other text is sent whole."""
    lines = text.strip().splitlines()
    if any("Paste everything below the line" in l for l in lines[:10]):
        for i, line in enumerate(lines):
            if line.strip() == "---":
                return "\n".join(lines[i + 1:]).strip()
    return text.strip()


def release_json(toc, zip_name):
    """The release.json WowUp reads (the BigWigs packager's format): which zip is for which game flavour."""
    meta = [{"flavor": WOWUP_FLAVOR[flavour(i)], "interface": i} for i in interfaces(toc)]
    return {"releases": [{"name": ADDON, "version": toc.get("Version"), "filename": zip_name, "nolib": False,
                          "metadata": meta}]}


def main(argv=None, env=None):
    env = dict(os.environ if env is None else env)
    ap = argparse.ArgumentParser(prog="upload-hosts.py", description=__doc__.split("\n")[0])
    ap.add_argument("--zip", required=True)
    ap.add_argument("--version", required=True)
    ap.add_argument("--changelog")
    ap.add_argument("--hosts", default=",".join(HOSTS))
    ap.add_argument("--beta", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--release-json")
    try:
        a = ap.parse_args(argv)
    except SystemExit as e:
        return 2 if e.code else 0
    hosts = [h.strip().lower() for h in a.hosts.split(",") if h.strip()]
    bad = [h for h in hosts if h not in HOSTS]
    if bad or not _VERSION_RE.match(a.version):
        say("bad usage: version must be x.y.z and hosts one of %s (got %s, %s)" % (",".join(HOSTS), a.version, a.hosts))
        return 2
    try:
        toc = check_zip(a.zip, a.version)
    except Refused as e:
        say("REFUSED, nothing sent: %s" % e)
        return 1
    say("%s checked: %s %s, Interface %s" % (os.path.basename(a.zip), ADDON, a.version, toc.get("Interface")))
    if a.release_json:
        with open(a.release_json, "w", encoding="utf-8") as f:
            json.dump(release_json(toc, os.path.basename(a.zip)), f, indent=2)
        say("wrote %s" % a.release_json)
        if not a.changelog:
            return 0
    if not a.changelog:
        say("bad usage: --changelog is needed for an upload")
        return 2
    with open(a.changelog, encoding="utf-8") as f:
        changelog = changelog_text(f.read())
    if not changelog:
        say("REFUSED, nothing sent: the changelog %s is empty" % a.changelog)
        return 1
    env["_zip"] = a.zip
    ok = True
    for h in hosts:
        try:
            ok = run_host(h, toc, a.version, changelog, a.beta, a.dry_run, env) and ok
        except Refused as e:
            say("%s: REFUSED, %s" % (NAMES[h], e))
            ok = False
    say("done: %s" % ("every chosen site uploaded or skipped" if ok else "a site FAILED (see above)"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
