# SPDX-License-Identifier: GPL-3.0-only
# Wuber Streamer Kit. Copyright (c) 2026 Anita Lift. See NOTICE.md.
"""Pop-up filter for the private chat overlay (your own screen only). Pure functions, no network, no files except the word list.

Fail-safe: anything doubtful is HIDDEN. A hidden message is not lost: it is still in YouTube / Twitch chat for you to read on the phone.
Rules (all hide): unknown source, empty or non-text, links, too long, repeated-letter spam, repeated-word spam, shouting,
mention floods, zalgo / invisible characters, blocked words (also hidden inside the author name).
The Gate class adds a per-person cooldown and a cap per minute, so one person cannot flood the screen.
Use:  python popup_filter.py "some message"   (prints SHOW or HIDE and the reason)
"""
import os, re, sys, time, unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCES = ("youtube", "twitch")          # public live chat only. Nothing else (never the game, whispers, Discord) is ever shown.
MAX_LEN = 120
MAX_AUTHOR_LEN = 40
LEET = str.maketrans({"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i", "|": "i", "+": "t"})
TLDS = ("com|net|org|io|gg|tv|ly|me|co|xyz|ru|cn|info|biz|app|dev|site|online|shop|store|live|link|click|top|cc|to|ws|tk|ml|ga|cf|gl|gd|"
        "uk|de|fr|us|ca|au|nz|eu|ch|be|nl|se|no|fi|dk|it|es|pl|br|jp|kr|in|id|vn|tr|ir|ua|cz|at|pt")
LINK_RE = re.compile(r"(https?\s*:|www\s*\.|ftp:|discord\.gg|t\.me|bit\.ly|//\w)"
                     r"|(\b[a-z0-9][a-z0-9-]*\s*(\.|\(dot\)|\[dot\]|\{dot\}|\bdot\b)\s*(" + TLDS + r")\b)", re.I)


def load_words(path=None):
    path = path or os.path.join(HERE, "blocked-words.txt")
    words = []
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.strip().lower()
                if line and not line.startswith("#"):
                    words.append(line)
    except OSError:
        pass
    return words


def _collapse(s):
    return re.sub(r"(.)\1+", r"\1", s)


def clean(text):
    """NFKC, drop invisible / control characters. Returns (text, had_junk)."""
    t = unicodedata.normalize("NFKC", text)
    out = []
    junk = False
    for ch in t:
        cat = unicodedata.category(ch)
        if cat in ("Cf", "Cc", "Co", "Cn", "Cs") and ch not in "\t":
            junk = True
            continue
        out.append(" " if ch in "\t\n\r" else ch)
    return "".join(out), junk


def _zalgo(text):
    run = 0
    for ch in unicodedata.normalize("NFD", text):
        run = run + 1 if unicodedata.category(ch) == "Mn" else 0
        if run > 2:
            return True
    return False


def has_blocked_word(text, words):
    low = text.lower().translate(LEET)
    tokens = re.findall(r"[a-z]+", low)
    # glue runs of single letters back together: "f u c k", "f.u.c.k"
    glued, run = [], []
    for tk in tokens + [""]:
        if len(tk) == 1:
            run.append(tk)
        else:
            if len(run) >= 3:
                glued.append("".join(run))
            run = []
    cands = {_collapse(t) for t in tokens} | {_collapse(g) for g in glued} | set(tokens) | set(glued)
    for w in words:
        cw = _collapse(w)
        if w in cands or cw in cands:
            return w
        # plural / suffix forms of the same word: fucking, shits, bitches
        for c in cands:
            if len(c) <= len(w) + 4 and (c.startswith(w) or c.startswith(cw)) and len(w) >= 4:
                return w
    return None


def decide(msg, words=None, max_len=MAX_LEN):
    """msg = {"source": "youtube"|"twitch", "author": str, "text": str}. Returns (show: bool, reason: str)."""
    words = load_words() if words is None else words
    if not isinstance(msg, dict):
        return False, "not a message"
    if str(msg.get("source", "")).lower() not in SOURCES:
        return False, "source is not YouTube or Twitch chat"
    text, author = msg.get("text"), msg.get("author")
    if not isinstance(text, str) or not isinstance(author, str):
        return False, "no text or no name"
    text, junk_t = clean(text)
    author, junk_a = clean(author)
    text, author = text.strip(), author.strip()
    if not text or not author:
        return False, "empty"
    if junk_t or junk_a:
        return False, "hidden characters"
    if _zalgo(text) or _zalgo(author):
        return False, "zalgo text"
    if len(text) > max_len:
        return False, "too long"
    if len(author) > MAX_AUTHOR_LEN:
        return False, "name too long"
    if LINK_RE.search(text) or LINK_RE.search(author):
        return False, "link"
    if re.search(r"(.)\1{7,}|(.{2,4})\2{4,}", text.lower()):
        return False, "repeated letters"
    toks = re.findall(r"\w+", text.lower())
    if len(toks) >= 5 and (max(toks.count(t) for t in set(toks)) >= 5 or len(set(toks)) / len(toks) < 0.35):
        return False, "repeated words"
    letters = [c for c in text if c.isalpha()]
    if len(letters) >= 10 and sum(c.isupper() for c in letters) / len(letters) > 0.7:
        return False, "shouting"
    if text.count("@") > 3:
        return False, "mention flood"
    w = has_blocked_word(text, words) or has_blocked_word(author, words)
    if w:
        return False, "blocked word"
    return True, "ok"


class Gate:
    """decide() plus a cooldown per person and a cap per minute. clock is injectable for tests."""

    def __init__(self, words=None, per_person_s=8.0, per_minute=20, clock=time.monotonic):
        self.words = load_words() if words is None else words
        self.per_person_s, self.per_minute, self.clock = per_person_s, per_minute, clock
        self.last = {}
        self.recent = []

    def check(self, msg):
        ok, why = decide(msg, self.words)
        if not ok:
            return False, why
        now = self.clock()
        who = (str(msg["source"]).lower(), msg["author"].strip().lower())
        if now - self.last.get(who, -1e9) < self.per_person_s:
            return False, "same person too soon"
        self.recent = [t for t in self.recent if now - t < 60]
        if len(self.recent) >= self.per_minute:
            return False, "too many a minute"
        self.last[who] = now
        self.recent.append(now)
        return True, "ok"


if __name__ == "__main__":
    ok, why = decide({"source": "twitch", "author": "viewer", "text": " ".join(sys.argv[1:])})
    print(("SHOW" if ok else "HIDE") + ": " + why)
