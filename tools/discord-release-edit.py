#!/usr/bin/env python3
"""tools/discord-release-edit.py: edit a release post that discord-release.yml already sent, in place (used by
.github/workflows/discord-release-fix.yml).

    python tools/discord-release-edit.py <release.json> [--dry-run]
        release.json: the output of gh release view <tag> --json name,tagName,body,url
        env WEBHOOK: the release webhook's URL (the secret DISCORD_RELEASES_WEBHOOK)
        env DISCORD_BOT_TOKEN: the bot token, only to read the channel's last 50 messages

It reads the webhook with its own URL (to learn its id and channel), reads the channel's last 50 messages with the bot token, finds the
one sent by that webhook whose text starts with "**<release name> is out**", builds the post again with tools/discord-release-message.py
and edits that message through the webhook. It never sends a new message, never deletes one, never pings anyone (allowed_mentions is
empty) and only touches the Wuber server. It prints only the message id and the HTTP status (and, with --dry-run, the new text, which is
public anyway); never the webhook URL or the token. Exit 0: edited, already up to date, or dry run; 1: no such post or Discord said no;
2: bad usage or a missing secret.
"""
import importlib.util
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

GUILD = "1578569449244594228"          # the Wuber Discord; the only server this tool may touch
API = "https://discord.com/api/v10"
USER_AGENT = "DiscordBot (https://github.com/WuberAddon/wuber, 1.0)"
HERE = os.path.dirname(os.path.abspath(__file__))


def _load_builder():
    spec = importlib.util.spec_from_file_location("discord_release_message", os.path.join(HERE, "discord-release-message.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


D = _load_builder()


class Refused(Exception):
    """Something this tool must not do (another server, a method other than GET or PATCH)."""


class Http:
    """One base URL (the webhook's, or the API with the bot token). Returns (status, json); error text never holds a secret."""

    def __init__(self, base, secret, headers=None, sleep=time.sleep):
        self._base = base
        self._secret = secret
        self._headers = dict(headers or {})
        self._sleep = sleep

    def request(self, method, path, body=None):
        if method not in ("GET", "PATCH"):
            raise Refused("refused to send %s" % method)
        data = None if body is None else json.dumps(body).encode("utf-8")
        headers = dict(self._headers, **{"User-Agent": USER_AGENT})
        if data is not None:
            headers["Content-Type"] = "application/json"
        for _ in range(6):
            req = urllib.request.Request(self._base + path, data=data, method=method, headers=headers)
            try:
                with urllib.request.urlopen(req, timeout=30) as r:
                    text = r.read().decode("utf-8")
                    return r.status, (json.loads(text) if text else {})
            except urllib.error.HTTPError as e:
                detail = e.read().decode("utf-8", "replace")[:300].replace(self._secret, "<secret>")
                if e.code == 429:
                    try:
                        wait = float(json.loads(detail).get("retry_after", 2))
                    except ValueError:
                        wait = 2.0
                    self._sleep(min(wait, 30) + 0.3)
                    continue
                try:
                    obj = json.loads(detail)
                except ValueError:
                    obj = {"message": detail}
                return e.code, obj
            except urllib.error.URLError as e:
                return 0, {"message": str(e.reason).replace(self._secret, "<secret>")}
        return 429, {"message": "still rate limited"}


def webhook_http(url):
    base = url.split("?", 1)[0].rstrip("/")
    return Http(base, base)


def bot_http(token):
    return Http(API, token, {"Authorization": "Bot " + token})


def release_name(rel):
    return (rel.get("name") or rel.get("tagName") or "").strip()


def find_post(messages, webhook_id, name):
    """The newest message sent by the webhook whose text starts with "**<name> is out**", else None."""
    start = "**%s is out**" % name
    for m in messages or []:
        if str(m.get("webhook_id") or "") == str(webhook_id) and (m.get("content") or "").startswith(start):
            return m
    return None


def run(rel, webhook, bot, dry_run=False, out=print):
    name = release_name(rel)
    if not name:
        out("The release has no name; nothing changed.")
        return 1
    status, hook = webhook.request("GET", "")
    if status != 200:
        out("Reading the webhook: HTTP %d; nothing changed." % status)
        return 1
    if str(hook.get("guild_id")) != GUILD:
        raise Refused("the webhook is not on the Wuber server; nothing changed")
    status, messages = bot.request("GET", "/channels/%s/messages?limit=50" % hook["channel_id"])
    if status != 200:
        out("Reading the channel: HTTP %d; nothing changed." % status)
        return 1
    msg = find_post(messages, hook.get("id"), name)
    if msg is None:
        out("No post for %s by the release webhook in the channel's last 50 messages; nothing changed." % name)
        return 1
    content = D.build(name, rel["url"], rel.get("body") or "")[:2000]
    if msg.get("content") == content:
        out("Message id %s: already up to date; nothing sent." % msg["id"])
        return 0
    if dry_run:
        out("Message id %s: dry run, nothing sent. The new text:" % msg["id"])
        out(content)
        return 0
    status, _ = webhook.request("PATCH", "/messages/%s" % msg["id"], {"content": content, "allowed_mentions": {"parse": []}})
    out("Message id %s: Discord answered HTTP %d" % (msg["id"], status))
    return 0 if status == 200 else 1


def main(argv, env=os.environ, out=print):
    args = [a for a in argv if a != "--dry-run"]
    if len(args) != 1 or args[0] in ("-h", "--help"):
        out(__doc__.strip())
        return 0 if args and args[0] in ("-h", "--help") else 2
    hook, token = env.get("WEBHOOK", ""), env.get("DISCORD_BOT_TOKEN", "")
    if not hook or not token:
        out("discord-release-edit: WEBHOOK and DISCORD_BOT_TOKEN must both be set; nothing changed.")
        return 2
    with open(args[0], encoding="utf-8") as f:
        rel = json.load(f)
    try:
        return run(rel, webhook_http(hook), bot_http(token), "--dry-run" in argv, out)
    except Refused as e:
        out("Refused: %s" % e)
        return 1


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv[1:]))
