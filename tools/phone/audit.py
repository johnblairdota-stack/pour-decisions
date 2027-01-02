#!/usr/bin/env python3
"""Phone controller audit: real games, simulated phones, every interaction checked.

Starts the game headless with test phones on (`--phonetest`, scripts/phone_test.gd),
connects simulated phones (fakephone.py) over the same WebSocket a real phone
uses, and checks each thing a phone can do: joining, the room code, P numbers,
reconnecting, the crew page (pick, taken jobs, characters, full help, lock in),
the job ticket for every job, the stick and every button reaching the chibi,
short taps, pause and the pause menu, swaps, and on climb days the seat cards,
step lists, the dogman's calls and the crane cab. Then each phone "plays" by
following only what its own screen shows (the pulsing button, the walk-to line
with the TV's arrow) and the report says, job by job, what it was asked to do,
what it pressed, and what the job paid.

    python3 tools/phone/audit.py --godot /path/to/godot [scenario ...] [--out DIR]
    python3 tools/phone/audit.py --list

Scenarios: see SCENARIOS below ("quick" is the CI one; "all" runs every one). Exit code 0 when every
check passed. The report is DIR/report.md plus DIR/<scenario>.json and the
game's log. Each run gets a throwaway user folder.
"""
import argparse
import json
import math
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fakephone import Phone  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
JOBS = ["boom", "line", "pump", "poker", "screed", "hose"]

# name: (game args, phones, what it covers, seconds of following play, stop when)
SCENARIOS = {
    "quick": {
        "args": ["--startlevel=11"], "phones": 2, "follow": 60, "until": None,
        "about": "Riverlight top floor, 2 phones: join, code, reconnect, crew page, buttons, pause, swaps (CI)",
        "tests": ["join", "lobby_picks", "lobby_lock", "buzz", "play_basics", "wallet", "pause", "swap", "race", "reconnect", "follow", "roam"]},
    "towerpick": {
        "args": ["--towerpick"], "phones": 2, "follow": 0, "until": None,
        "about": "The real start with 2 phones: crew page, HOLD TO START on the phone, the hand of towers, a card, the flight, the job",
        "tests": ["join", "tower"]},
    "topout": {
        "args": ["--startlevel=11"], "phones": 2, "follow": 0, "until": None,
        "about": "Riverlight top floor to the top-out, 2 phones: signing the top slab on the phones",
        "tests": ["join", "lobby_lock", "sign"]},
    "crew6": {
        "args": ["--startlevel=11"], "phones": 6, "follow": 240, "until": None,
        "about": "Riverlight top floor, a full crew of 6 phones: P1-P6, the 7th turned away, every job's ticket and buttons, then a pour played only from the phones",
        "tests": ["join", "full", "lobby_lock", "play_basics", "follow"]},
    "spire6": {
        "args": ["--site=spire", "--startlevel=34"], "phones": 6, "follow": 240, "until": None,
        "about": "Spire top floor, 6 phones: tickets and buttons on the Spire pour",
        "tests": ["join", "lobby_lock", "play_basics", "follow"]},
    "pump_solo": {
        "args": ["--startlevel=3", "--rocktest"], "phones": 1, "follow": 300, "until": None, "pick": "pump",
        "about": "Riverlight level 3, 1 phone on the pump with bots on the rest: prime on low (X), grease the S-tube, the water box, the rock on the grate (pump_checks.gd)",
        "tests": ["join", "lobby_lock", "play_basics", "follow"]},
    "riverlight_climb": {
        "args": ["--startlevel=4"], "phones": 6, "follow": 600, "until": "climb_done",
        "about": "Riverlight climb day, 6 phones: climb seat cards and steps, the dogman's calls, tag lines, crane cab",
        "tests": ["join", "lobby_lock", "climb"]},
    "riverlight_rigger": {
        "args": ["--startlevel=4"], "phones": 1, "follow": 600, "until": "climb_done", "pick": "pump",
        "about": "Riverlight climb day, 1 phone on the rigger with bots on the rest: the bolt-up moves on the phone's pad (podger, bolt in, nut, torque wrench, paint mark)",
        "tests": ["join", "lobby_lock", "climb"]},
    "spire_climb": {
        "args": ["--site=spire", "--startlevel=31"], "phones": 6, "follow": 900, "until": "climb_done",
        "about": "Spire column climb day, 6 phones: rigger and dogger step lists, the cab seat, crane op controls",
        "tests": ["join", "lobby_lock", "climb"]},
    "boomtruck": {
        "args": ["--boomtruck"], "phones": 3, "follow": 420, "until": None,
        "about": "Boom truck tutorial (Bowen Hills), 3 phones: outriggers, boom up, the end hose's pinch, sponge and coil, the pump op's tip-ins and valve, all as moves on the phone's pad",
        "tests": ["join", "lobby_lock", "play_basics", "follow"]},
    "spire_dog_radio": {
        "args": ["--site=spire", "--startlevel=31"], "phones": 1, "follow": 900, "until": "climb_done", "pick": "line", "pads": True,
        "about": "Spire climb day, 1 phone on the bottom dogger with the radio pad (it says g pads crane 1): STOP STOP, TALK + HOIST UP / LOWER to creep, DOWN SLOW onto the pipe",
        "tests": ["join", "lobby_lock", "climb"]},
    "spire_install": {
        "args": ["--site=spire", "--startlevel=1"], "phones": 6, "follow": 900, "until": "climb_done",
        "about": "Spire install day, 6 phones: install seat cards and step lists",
        "tests": ["join", "lobby_lock", "climb"]},
    "tutorial": {
        "args": ["--tutorial"], "phones": 3, "follow": 600, "until": "climb_done",
        "about": "Water tower tutorial, 3 phones: erection day cards and steps",
        "tests": ["join", "lobby_lock", "climb"]},
}


class Report:
    def __init__(self, name):
        self.name = name
        self.checks = []    # [ok, id, what, detail]
        self.notes = []
        self.jobs = {}      # per phone/job: what it saw and did

    def check(self, ok, cid, what, detail=""):
        self.checks.append([bool(ok), cid, what, str(detail)])
        print("  %s  %-22s %s%s" % ("PASS" if ok else "FAIL", cid, what, ("  (" + str(detail) + ")") if detail and not ok else ""), flush=True)
        return ok

    def note(self, text):
        self.notes.append(text)
        print("  note: " + text, flush=True)

    @property
    def failed(self):
        return [c for c in self.checks if not c[0]]


class Game:
    """One headless game with test phones on. Only ever kills its own process."""

    def __init__(self, godot, args, nphones, out_dir, name, extra=0):
        self.home = tempfile.mkdtemp(prefix="pd-phone-")
        self.log_path = os.path.join(out_dir, name + ".log")
        env = dict(os.environ, HOME=self.home, XDG_DATA_HOME=self.home + "/.local/share", XDG_CONFIG_HOME=self.home + "/.config")
        cmd = [godot, "--headless", "--path", ROOT, "--", "--autotest", "--phonetest=%d" % (nphones + extra)] + args
        self.cmd = cmd
        self.logf = open(self.log_path, "w")
        self.proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env, text=True, bufsize=1)
        self.lines = []
        self.code = ""
        self.ws = 0
        self.http = 0
        self._t = threading.Thread(target=self._pump, daemon=True)
        self._t.start()

    def _pump(self):
        for line in self.proc.stdout:
            self.logf.write(line)
            self.logf.flush()
            self.lines.append(line.rstrip("\n"))
            m = re.search(r"\[phones\] listening: \S*?:(\d+) .* code (\d{4}) ws (\d+)", line)
            if m:
                self.http, self.code, self.ws = int(m.group(1)), m.group(2), int(m.group(3))

    def wait_ready(self, timeout=300):
        end = time.time() + timeout
        while time.time() < end and not self.code and self.proc.poll() is None:
            time.sleep(0.2)
        return bool(self.code)

    def has(self, pat):
        rx = re.compile(pat)
        return any(rx.search(ln) for ln in self.lines)

    def errors(self):
        rx = re.compile(r"SCRIPT ERROR|^ERROR:|Parse Error|Invalid call|Invalid access")
        skip = re.compile(r"at exit|leaked|PagedAllocator")
        out = []
        for i, ln in enumerate(self.lines):
            if rx.search(ln) and not skip.search(ln):
                out.append(" | ".join(self.lines[i:i + 3]))
        return out

    def stop(self):
        if self.proc.poll() is None:
            self.proc.send_signal(signal.SIGTERM)
            try:
                self.proc.wait(10)
            except subprocess.TimeoutExpired:
                self.proc.kill()
        self._t.join(5)
        self.logf.close()
        # (keep the phones' move log, user://move_log.csv, next to the game's log)
        for root, _dirs, files in os.walk(self.home):
            if "move_log.csv" in files:
                shutil.copy(os.path.join(root, "move_log.csv"), self.log_path[:-4] + "_move_log.csv")
                break
        shutil.rmtree(self.home, ignore_errors=True)


def new_phone(g, i):
    return Phone("audit-phone-%02d-%s" % (i, os.urandom(3).hex()), g.code, g.ws, name="phone%d" % i)


# (no --fixed-fps: the game runs in real seconds, at a person's pace, the way the
# phones do; phone_test.gd caps it at 60 fps)

# ---------------------------------------------------------------- the tests

def t_join(g, rep, phones, n):
    # A phone without the room code is turned away
    bad = Phone("audit-nocode-%s" % os.urandom(3).hex(), g.code, g.ws)
    got = bad.connect(wait=4.0, code="0000" if g.code != "0000" else "1111")
    rep.check(got == 0 and "code" in bad.raw, "join.code", "a wrong room code gets 'code' back and no seat", bad.raw[:3])
    bad.close()
    for i in range(n):
        ph = new_phone(g, i + 1)
        ph.connect()
        phones.append(ph)
    nums = [ph.p for ph in phones]
    rep.check(nums == list(range(1, n + 1)), "join.numbers", "phones get P1, P2... in the order they join (lowest free)", nums)
    for ph in phones:
        ok = ph.wait_for(lambda q: q.screen == "lobby" and "roster" in q.last and "card" in q.last, 8)
        rep.check(ok, "join.lobby.P%d" % ph.p, "P%d's phone shows the crew page with the roster and a ticket" % ph.p, ph.screen)
    r = phones[0].last.get("roster", {}).get("r", [])
    rep.check(sorted(e["id"] for e in r) == sorted(JOBS), "join.roster", "the roster lists all six jobs", [e.get("id") for e in r])
    rep.check(phones[0].last.get("state", {}).get("first") is True and all(not ph.last.get("state", {}).get("first") for ph in phones[1:]),
              "join.starter", "only P1 is told it starts the day")
    # A dropped phone that comes back with its token keeps its P number and job
    if n >= 2:
        ph = phones[-1]
        before = (ph.p, ph.dbg().get("role"))
        ph.close()
        time.sleep(1.0)
        again = Phone(ph.token, g.code, g.ws, name=ph.name)
        again.connect()
        after = (again.p, again.dbg().get("role"))
        rep.check(before == after and after[0] != 0, "join.reconnect", "a phone that drops and reconnects keeps its P number and job", "%s -> %s" % (before, after))
        phones[-1] = again


def t_full(g, rep, phones, n):
    extra = new_phone(g, 99)
    got = extra.connect(wait=4.0)
    rep.check(got == 0 and "full" in extra.raw, "join.full", "a 7th phone is told the crew is full", extra.raw[:3])
    extra.close()


def t_lobby_picks(g, rep, phones, n):
    a, b = phones[0], phones[1]
    ra, rb = a.dbg().get("role"), b.dbg().get("role")
    b.toasts.clear()
    b.pick(ra)
    time.sleep(0.6)
    rep.check(b.dbg().get("role") == rb and any(("P%d has that job" % a.p) in t for t in b.toasts),
              "lobby.taken", "picking a job another person has says so and changes nothing", b.toasts[-1:] or "no toast")
    free = [j for j in JOBS if j not in (ra, rb)]
    b.pick(free[0])
    ok = b.wait_for(lambda q: q.dbg(1).get("role") == free[0], 3)
    ok = ok and b.wait_for(lambda q: q.last.get("card", {}).get("role") == free[0], 3)
    rep.check(ok, "lobby.pick", "picking a free job moves you to it and the ticket follows",
              "wanted %s: game says %s, ticket says %s" % (free[0], b.dbg().get("role"), b.last.get("card", {}).get("role")))
    name0 = b.last.get("state", {}).get("name")
    b.char(1)
    ok = b.wait_for(lambda q: q.last.get("state", {}).get("name") not in (None, name0), 3)
    rep.check(ok, "lobby.char", "the character arrows change who you play", "%s -> %s" % (name0, b.last.get("state", {}).get("name")))
    was = bool(b.last.get("state", {}).get("new"))
    b.send("new %d" % (0 if was else 1))
    ok = b.wait_for(lambda q: bool(q.last.get("state", {}).get("new")) != was, 3)
    rep.check(ok, "lobby.fullhelp", "FULL HELP toggles from the phone", "%s -> %s" % (was, b.last.get("state", {}).get("new")))
    b.send("new %d" % (1 if was else 0))
    b.lock()
    ok = b.wait_for(lambda q: q.last.get("state", {}).get("locked") is True, 3)
    rep.check(ok, "lobby.lock", "lock in shows as locked")
    r_locked = b.dbg().get("role")
    b.pick(free[1])
    time.sleep(0.6)
    rep.check(b.dbg().get("role") == r_locked, "lobby.locked_pick", "a locked-in phone can't change job by accident")
    rl = [e for e in b.last.get("roster", {}).get("r", []) if e.get("p") == b.p]
    rep.check(bool(rl) and rl[0].get("lock") is True, "lobby.roster_lock", "the roster shows them locked in for everyone")
    b.unlock()
    ok = b.wait_for(lambda q: q.last.get("state", {}).get("locked") is False, 3)
    rep.check(ok, "lobby.unlock", "unlock works")


def t_lobby_lock(g, rep, phones, n):
    if SCENARIOS.get(rep.name, {}).get("pads"):
        for ph in phones:
            ph.send("g pads crane 1")
    want = SCENARIOS.get(rep.name, {}).get("pick")
    if want and phones:
        phones[0].pick(want)
        time.sleep(0.5)
    for ph in phones:
        ph.lock()
    ok = all(ph.wait_for(lambda q: q.screen not in ("lobby", ""), 240) for ph in phones)
    rep.check(ok, "lobby.start", "once everyone's locked in the day starts on every phone", [ph.screen for ph in phones])


def wait_play(phones, timeout):
    return all(ph.wait_for(lambda q: q.screen == "play" and q.dbg(1).get("phase") not in ("roles", "select", ""), timeout, 0.5) for ph in phones)


def t_play_basics(g, rep, phones, n):
    ok = wait_play(phones, 400)
    rep.check(ok, "play.on", "every phone reaches the play screen", [ph.screen for ph in phones])
    for ph in phones:
        d = ph.dbg()
        card = ph.last.get("card", {})
        role = d.get("role")
        rep.check(card.get("role") == role and card.get("name") and card.get("goal") and len(card.get("steps", [])) >= 2,
                  "card.%s" % role, "P%d's ticket is for their own job (%s) with a goal and steps" % (ph.p, role),
                  "card %s, %d steps" % (card.get("role"), len(card.get("steps", []))))
        rep.check(d.get("remote") == 1 and d.get("ai") is True and d.get("bot") is False, "seat.%s" % role,
                  "P%d's chibi is driven by the phone (not a bot)" % ph.p, d)
    # Stick and every button reach the chibi (on the phone that's least likely to wreck the pour)
    ph = sorted(phones, key=lambda q: ["hose", "screed", "poker", "line", "pump", "boom"].index(q.dbg().get("role", "boom")))[0]
    role = ph.dbg().get("role")
    ph.stick(0.7, 0.0)
    time.sleep(0.4)
    d = ph.dbg()
    rep.check(abs(d.get("move", [0, 0])[0] - 0.7) < 0.05 or d.get("firm"), "input.stick", "the stick reaches the chibi (%s)" % role, d.get("move"))
    rep.check(not d.get("covering") or d.get("firm"), "input.uncover", "moving the stick takes a covered job back")
    ph.stick(0, 0)
    for b in ["A", "X", "Y", "B"]:
        ph.press(b)
        time.sleep(0.35)
        down = ph.dbg().get(b)
        ph.release(b)
        time.sleep(0.35)
        up = ph.dbg().get(b)
        rep.check(down is True and up is False, "input." + b, "holding %s on the phone holds it in the game, letting go lets go" % b, "down %s up %s" % (down, up))
    # A quick tap (down and up in one packet) still counts for MIN_TAP_MS
    ph.send("d A")
    ph.send("u A")
    d = ph.dbg(1)
    rep.check(d.get("A") is True, "input.tap", "a very quick tap still reaches the game", d.get("A"))
    time.sleep(0.3)
    rep.check(ph.dbg().get("A") is False, "input.tap_up", "and lets go after it")
    cues_seen = sum(1 for p2 in phones if p2.cues())
    rep.note("%d of %d phones had a pulsing button right now" % (cues_seen, len(phones)))


def t_pause(g, rep, phones, n):
    a = phones[-1]
    a.menu()
    ok = all(ph.wait_for(lambda q: q.screen == "pause", 4) for ph in phones)
    d = a.dbg()
    rep.check(ok and d.get("pause", {}).get("on"), "pause.open", "the phone's menu button pauses the game, every phone shows Smoko", [ph.screen for ph in phones])
    items = d.get("pause", {}).get("items", [])
    rep.note("Smoko menu: " + ", ".join(i[1] or i[0] for i in items))
    i0 = d.get("pause", {}).get("index", 0)
    a.stick(0, 1)
    time.sleep(0.5)
    a.stick(0, 0)
    time.sleep(0.3)
    i1 = a.dbg().get("pause", {}).get("index", 0)
    rep.check(i1 == min(i0 + 1, len(items) - 1), "pause.stick", "stick down moves down the Smoko menu", "%s -> %s" % (i0, i1))
    a.stick(0, -1)
    time.sleep(0.5)
    a.stick(0, 0)
    time.sleep(0.3)
    a.tap("B")
    ok = all(ph.wait_for(lambda q: q.screen == "play", 4) for ph in phones)
    rep.check(ok and not a.dbg().get("pause", {}).get("on"), "pause.back", "B on the phone closes Smoko and play carries on", [ph.screen for ph in phones])
    a.menu()
    a.wait_for(lambda q: q.screen == "pause", 3)
    a.menu()
    ok = a.wait_for(lambda q: q.screen == "play", 4)
    rep.check(ok, "pause.toggle", "the menu button toggles Smoko off again")


def t_swap(g, rep, phones, n):
    a, b = phones[0], phones[1]
    da, db = a.dbg(), b.dbg()
    bots = [e["id"] for e in a.last.get("roster", {}).get("r", []) if e.get("p") == 0 and e["id"] in JOBS]
    if not bots:
        rep.note("no bot jobs to swap to")
        return
    to = bots[0]
    a.toasts.clear()
    a.swap(db.get("role"))
    time.sleep(0.8)
    rep.check(a.dbg().get("role") == da.get("role") and any("taken" in t for t in a.toasts), "swap.taken",
              "swapping to a person's job says it's taken", a.toasts[-1:] or "no toast")
    a.swap(to)
    ok = a.wait_for(lambda q: q.dbg(1).get("role") == to, 4)
    rep.check(ok and a.wait_for(lambda q: q.last.get("card", {}).get("role") == to, 3), "swap.move", "a swap to a bot's job moves you and your ticket (%s -> %s)" % (da.get("role"), to),
              a.last.get("card", {}).get("role"))
    rr = [e for e in a.last.get("roster", {}).get("r", []) if e["id"] == to]
    rep.check(bool(rr) and rr[0].get("p") == a.p, "swap.roster", "the roster shows them on the new job")
    rep.check(a.p == da.get("p"), "swap.number", "they keep their P number")
    a.press("A")
    time.sleep(0.3)
    rep.check(a.dbg().get("A") is True, "swap.input", "the phone drives the new job's chibi")
    a.release("A")
    a.swap(da.get("role"))
    a.wait_for(lambda q: q.dbg(1).get("role") == da.get("role"), 4)


def t_buzz(g, rep, phones, n):
    # (each phone's had a buzz pattern by now: joining, locking in)
    for ph in phones:
        rep.check(any(r.startswith("v ") for r in ph.raw), "buzz.P%d" % ph.p, "P%d's phone got buzz patterns from the game" % ph.p)


def t_wallet(g, rep, phones, n):
    a = phones[0]
    shop = a.last.get("shop", {})
    rep.check(len(shop.get("utes", [])) > 0, "wallet.shop", "the phone has the wallet shop's utes and kit", len(shop.get("utes", [])))
    w = a.last.get("wallet", {})
    rep.check("cash" in w and w.get("name"), "wallet.state", "the phone has the wallet (name, cash, this pour)", w.get("cash"))
    a.ute_sets.clear()
    a.send("wallet 1")
    a.send("preview garage -")
    time.sleep(0.4)
    rep.check(a.dbg().get("move") == [0.0, 0.0], "wallet.still", "with the wallet open the chibi stands still")
    # The turning ute: one set all the way round, sent once, then nothing streaming
    ok = a.wait_for(lambda q: q.ute_set is not None and q.ute_set.get("t1") is not None, 8)
    st = a.ute_set or {}
    rep.check(ok, "wallet.ute_set", "opening the wallet sends the turning ute once all the way round",
              "%d/%s angles in %.1f s, %d KB" % (len(st.get("got", ())), st.get("n"), (st.get("t1") or time.time()) - st.get("t0", time.time()), st.get("bytes", 0) // 1024))
    if ok:
        got0 = sum(len(x["got"]) for x in a.ute_sets)
        time.sleep(2.0)
        rep.check(sum(len(x["got"]) for x in a.ute_sets) == got0, "wallet.ute_quiet", "once the set's there nothing more streams (the phone spins it)")
        # Away to another ute and back: the phone already has that one, so it's only told to show it
        other = [u["id"] for u in shop.get("utes", []) if u.get("id")]
        if len(other) > 1:
            a.send("preview utes " + other[-1])
            a.wait_for(lambda q: q.ute_set is not None and q.ute_set.get("t1") is not None and q.ute_set["key"] != st["key"], 8)
            n_before = len(a.ute_sets)
            a.send("preview garage -")
            a.wait_for(lambda q: len(q.ute_sets) > n_before, 4)
            time.sleep(1.0)
            back = a.ute_sets[-1] if len(a.ute_sets) > n_before else {}
            rep.check(back.get("key") == st["key"] and len(back.get("got", ())) == 0, "wallet.ute_cached",
                      "going back to a ute it's shown already sends no pictures again", "%s, %d angles" % (back.get("key"), len(back.get("got", ()))))
            # (a phone that lost it asks, and gets the set again)
            a.send("uneed " + st["key"])
            ok = a.wait_for(lambda q: q.ute_set is not None and q.ute_set["key"] == st["key"] and q.ute_set.get("t1") is not None, 8)
            rep.check(ok, "wallet.ute_resend", "a phone that's lost a set asks and gets it again")
    uid = shop.get("utes", [{}])[-1].get("id", "")
    a.send("preview utes " + uid)
    a.send("buy " + uid)
    ok = a.wait_for(lambda q: q.last.get("bought", {}).get("id") == uid, 4)
    why = a.last.get("bought", {}).get("why", "")
    rep.check(ok and (why != "" or w.get("cash", 0) > 0), "wallet.buy", "buying a ute you can't afford says why, and buys nothing", why or "bought with no reason")
    a.send("wallet 0")


def t_race(g, rep, phones, n):
    """Two phones swap to the same bot job in the same instant: one gets it."""
    a, b = phones[0], phones[1]
    ra, rb = a.dbg().get("role"), b.dbg().get("role")
    bots = [e["id"] for e in a.last.get("roster", {}).get("r", []) if e.get("p") == 0 and e["id"] in JOBS]
    if not bots:
        rep.note("race: no bot job free")
        return
    to = bots[0]
    a.toasts.clear()
    b.toasts.clear()
    a.swap(to)
    b.swap(to)
    time.sleep(1.2)
    na, nb = a.dbg().get("role"), b.dbg().get("role")
    winners = [x for x in (na, nb) if x == to]
    rep.check(len(winners) == 1 and na != nb, "race.swap", "two phones swapping to the same job at once: exactly one gets it", "%s, %s" % (na, nb))
    loser = b if na == to else a
    rep.check(any("taken" in t for t in loser.toasts), "race.toast", "the other is told it's taken", loser.toasts[-1:] or "no toast")
    # (both press at once too: each phone's A reaches its own chibi only)
    a.press("A")
    b.press("A")
    time.sleep(0.3)
    rep.check(a.dbg().get("A") is True and b.dbg().get("A") is True, "race.buttons", "both phones holding A at once: each chibi gets it")
    a.release("A")
    b.release("A")
    a.swap(ra)
    b.swap(rb)
    time.sleep(1.0)


def t_reconnect_play(g, rep, phones, n):
    """A phone drops out mid-pour (Wi-Fi blip, screen lock) and comes back."""
    b = phones[-1]
    before = b.dbg()
    b.close()
    time.sleep(2.5)
    again = Phone(b.token, g.code, g.ws, name=b.name)
    again.connect()
    ok = again.wait_for(lambda q: q.screen == "play" and "card" in q.last, 6)
    after = again.dbg()
    rep.check(ok and after.get("p") == before.get("p") and after.get("role") == before.get("role") and after.get("remote") == 1,
              "reconnect.play", "a phone that drops mid-pour comes back to the same chibi, job and ticket",
              "%s/%s -> %s/%s" % (before.get("p"), before.get("role"), after.get("p"), after.get("role")))
    phones[-1] = again


def pause_pick(ph, action, timeout=4):
    """Opens Smoko on this phone and chooses `action` with the stick and A, like a thumb."""
    ph.menu()
    if not ph.wait_for(lambda q: q.screen == "pause", timeout):
        return False
    for _ in range(12):
        pz = ph.dbg().get("pause", {})
        items = [i[0] for i in pz.get("items", [])]
        if action not in items:
            return False
        at, want = pz.get("index", 0), items.index(action)
        if at == want:
            break
        ph.stick(0, 1 if want > at else -1)
        time.sleep(0.35)
        ph.stick(0, 0)
        time.sleep(0.3)
    ph.tap("A")
    return True


def t_roam(g, rep, phones, n):
    a = phones[0]
    ok = pause_pick(a, "explore")
    ok = ok and a.wait_for(lambda q: q.screen == "roam", 8)
    rep.check(ok, "roam.open", "Knock off from the phone's Smoko menu takes you off the clock", a.screen)
    if not ok:
        return
    rep.check(a.wait_for(lambda q: q.last.get("roam", {}).get("m") == "walk", 4), "roam.state", "the phone gets the free-roam controls (walking)", a.last.get("roam"))
    p0 = a.dbg().get("pos", [0, 0, 0])
    a.stick(0, -1)
    time.sleep(2.0)
    a.stick(0, 0)
    a.send("rd 0.05 0")
    time.sleep(0.3)
    p1 = a.dbg().get("pos", [0, 0, 0])
    moved = ((p1[0] - p0[0]) ** 2 + (p1[2] - p0[2]) ** 2) ** 0.5
    rep.check(moved > 1.0, "roam.walk", "the stick walks them round off the clock", "%.1f m" % moved)
    a.hold("B", 1.6)
    ok = a.wait_for(lambda q: q.screen == "play", 8)
    rep.check(ok, "roam.back", "holding B brings them back to the job", a.screen)


def t_sign(g, rep, phones, n):
    # (the phones play the top pour themselves till the signing screen comes up)
    follow(g, rep, phones, 1500, "sign")
    ok = all(ph.wait_for(lambda q: q.screen == "sign", 1500, 1.0) for ph in phones)
    rep.check(ok, "sign.on", "the top slab's signing screen comes up on every phone", [ph.screen for ph in phones])
    if not ok:
        return
    left = phones[0].last.get("state", {}).get("left")
    rep.check(isinstance(left, int) and left > 0, "sign.clock", "the phone shows the seconds left to sign", left)
    for ph in phones:
        for i in range(12):
            ph.send("ink %.3f %.3f" % (0.2 + 0.05 * i, 0.5 + 0.2 * ((-1) ** i) * 0.5))
            time.sleep(0.05)
        ph.send("inkup")
        ph.send("inkok")
    ok = all(ph.wait_for(lambda q: q.last.get("state", {}).get("done") is True or q.screen != "sign", 6) for ph in phones)
    rep.check(ok, "sign.done", "drawing then OK on the phone signs it")
    ok = all(ph.wait_for(lambda q: q.screen != "sign", 40) for ph in phones)
    rep.check(ok, "sign.next", "once everyone's signed the game moves on", [ph.screen for ph in phones])


def t_tower(g, rep, phones, n):
    """The real start order with phones: crew page, HOLD TO START, the hand of towers, a card, the flight."""
    for ph in phones:
        ph.lock()
    first = [ph for ph in phones if ph.last.get("state", {}).get("first")]
    ok = all(ph.wait_for(lambda q: (q.last.get("state", {}).get("count") or -1) > 0, 10) for ph in phones)
    rep.check(ok and bool(first), "tower.count", "everyone locked in: the phones count down, P1 is offered START", [ph.last.get("state", {}).get("count") for ph in phones])
    if not first:
        return
    st = first[0]
    st.send("start")
    ok = all(ph.wait_for(lambda q: q.screen == "tower", 10) for ph in phones)
    rep.check(ok, "tower.page", "P1's HOLD TO START brings up the hand of towers on every phone", [ph.screen for ph in phones])
    if not ok:
        return
    name0 = st.last.get("state", {}).get("tower", "")
    st.stick(1, 0)
    time.sleep(0.6)
    st.stick(0, 0)
    time.sleep(0.8)
    name1 = st.last.get("state", {}).get("tower", "")
    rep.check(name0 != "" and name1 != "", "tower.name", "the phone names the tower card in focus", "%s -> %s" % (name0, name1))
    st.stick(-1, 0)
    time.sleep(0.6)
    st.stick(0, 0)
    time.sleep(0.8)
    st.tap("A")
    seen = []
    end = time.time() + 400
    while time.time() < end:
        s_ = st.screen + ("+fly" if st.last.get("state", {}).get("flying") else "")
        if not seen or seen[-1] != s_:
            seen.append(s_)
        if st.screen == "play":
            break
        time.sleep(0.5)
    rep.check("play" in seen, "tower.flow", "A on a card flies to the tower, the floor pick, then the job", " > ".join(seen))


class Follower(threading.Thread):
    """Plays a job from the phone alone: the pulsing button (held while it shows a
    hold bar, tapped otherwise), the stick the way the TV's arrow points when the
    phone says "Walk to...", the crane cab's arrow. Writes down what it saw."""

    def __init__(self, ph, secs, stop_evt):
        super().__init__(daemon=True)
        self.ph, self.secs, self.stop_evt = ph, secs, stop_evt
        self.seen = {}      # phase -> {cards, verbs, steps, presses, ...}
        self.err = ""
        self.dogcal = []    # the dogman's dial, once: [call, stick angle, lit, legs moved dot]
        self.try_cab = False
        self._stuck_pos, self._stuck_t, self._side = None, 0.0, 1   # (walking round a wall)  # (one phone tries the cab seat when it opens)
        self.cabswap = None

    def _legs_mid(self):
        legs = self.ph.last.get("dog", {}).get("legs") or []
        if len(legs) < 4:
            return None
        return (sum(l[0] for l in legs) / 4.0, sum(l[1] for l in legs) / 4.0)

    def _calibrate_dog(self, held):
        """Pushes the stick at each call on the dial in turn: the call that lights must be the
        one drawn there, and the load's legs on the dial must move the way the stick pushed."""
        ph = self.ph
        if held:
            ph.release(held)
        out = []
        for call, ang in list(ph.last.get("dog", {}).get("c", [])):
            a = math.radians(ang)
            # (the load swings on: let it settle first, then time the push after the radio and
            # the crane have caught up, or the last call's carry-on reads as this one going backwards)
            prev, still_t = self._legs_mid(), time.time() + 6.0
            while time.time() < still_t:
                time.sleep(0.5)
                now_m = self._legs_mid()
                if prev and now_m and abs(now_m[0] - prev[0]) + abs(now_m[1] - prev[1]) < 0.02:
                    break
                prev = now_m
            ph.stick(math.cos(a), math.sin(a))
            time.sleep(1.2)
            m0 = self._legs_mid()
            time.sleep(2.0)
            lit = ph.last.get("dog", {}).get("lit", "")
            m1 = self._legs_mid()
            ph.stick(0, 0)
            time.sleep(0.5)
            dot = None
            if m0 and m1:
                dx, dy = m1[0] - m0[0], m1[1] - m0[1]
                if (dx * dx + dy * dy) ** 0.5 > 0.04:
                    dot = (dx * math.cos(a) + dy * math.sin(a)) / (dx * dx + dy * dy) ** 0.5
            out.append([call, ang, lit, dot])
            if not ph.last.get("dog", {}).get("on"):
                break
        return out or [["", 0, "", None]]

    def _rec(self, phase):
        return self.seen.setdefault(phase, {"roles": set(), "cards": {}, "verbs": {}, "go": set(), "now_steps": set(),
                                            "presses": 0, "holds": 0, "walks": 0, "covered": 0, "pour0": None, "pour1": None,
                                            "dog": False, "tag": False, "cab": False, "arrows": set(), "secs": 0.0, "idle_secs": 0.0})

    def run(self):
        ph = self.ph
        end = time.time() + self.secs
        held = ""
        walking = False
        last_tap = 0.0
        d = {}
        last_d = 0.0
        was_cov = False
        while time.time() < end and not self.stop_evt.is_set() and not ph.closed:
            now = time.time()
            if now - last_d > 0.5:
                d = ph.dbg(1.0) or d
                last_d = time.time()
            phase = d.get("phase", "?")
            if os.environ.get("AUDIT_TRACE") and now - getattr(self, "_tr", 0) > 3:
                self._tr = now
                print("TRACE", phase, {k: d.get(k) for k in ("pos", "zone", "stick", "go", "busy", "goal", "via")}, ph.last.get("now", {}).get("verb"), ph.last.get("now", {}).get("move"), flush=True)
            r = self._rec(phase)
            r["secs"] += 0.1
            r["roles"].add(d.get("role", ""))
            card = ph.last.get("card", {})
            key = "%s|%s" % (card.get("role"), card.get("name"))
            r["cards"][key] = {"name": card.get("name"), "goal": card.get("goal"), "steps": card.get("steps", [])}
            nw = ph.last.get("now", {})
            if nw.get("i", -1) >= 0:
                r["now_steps"].add(nw.get("i"))
            if nw.get("go"):
                r["go"].add(nw.get("go"))
            if nw.get("arrow"):
                r["cab"] = True
                r["arrows"].add(nw.get("verb", ""))
            if ph.last.get("dog", {}).get("on"):
                r["dog"] = True
            if ph.last.get("tagline", {}).get("on"):
                r["tag"] = True
            if d.get("covering") and not was_cov:
                r["covered"] += 1
            was_cov = bool(d.get("covering"))
            if r["pour0"] is None:
                r["pour0"] = d.get("pour", 0)
            r["pour1"] = d.get("pour", 0)
            if ph.screen != "play":
                time.sleep(0.1)
                continue
            cues = ph.cues()
            # (a person reads the whole screen before putting down or stepping off: never on a
            # stale look, or they'd climb on and straight back off)
            if any(c["verb"] in ("put down", "step off") for c in cues) and time.time() - last_d > 0.3:
                d = ph.dbg(1.0) or d
                last_d = time.time()
            # (a person told where to go doesn't just put it down or step off: they go)
            if d.get("go") and d.get("stick"):
                cues = [c for c in cues if c["verb"] not in ("put down", "step off")]
            # (inside the last few metres the phone stops saying where, but the TV's ring shows the
            # spot: a person walks onto it rather than pressing whatever else pulses)
            gl = d.get("goal") or []
            if d.get("zone") in ("deck", "ground") and not d.get("via") and len(gl) > 3 and gl[3] > 1.0 and d.get("stick") \
                    and not any(c["urgent"] for c in cues) and d.get("busy") == "":
                cues = []
                d = dict(d, go=d.get("go") or "the ring on the TV")
            # On a ladder with the phone saying which way: the stick, till they're there
            # (the phone says let go of the stick: a person does, and stands where they are)
            if any("let go of the stick" in c["verb"] for c in cues):
                ph.stick(0, 0)
                walking = False
                time.sleep(0.1)
                continue
            if d.get("zone") == "ladder" and d.get("stick") and (d.get("go") or d.get("goal")):
                cues = []
            # The rigger lining up the holes: the TV's bubble says which way to push the stick
            cl = d.get("climb") or {}
            if cl.get("stage") == "pin" and cl.get("pin") == "align" and not any(c["verb"].startswith("podger") for c in cues):
                if held:
                    ph.release(held)
                    held = ""
                ph.stick(0, -0.5 if cl.get("off", 0) < 0 else 0.5)
                time.sleep(0.15)
                ph.stick(0, 0)
                last_d = 0.0
                continue
            # The other move-pad moves (motion.gd): a jack stroke, a podger or bolt flick, shoving
            # the section in, circling a nut down, the paint pen, and holding the torque wrench to
            # let go on gold
            mv = nw.get("move")
            # The radio pad (a phone that said "g pads crane 1"): STOP STOP on the mark, TALK held on
            # HOIST UP or LOWER while there's mm to go, silence (let go) on the mark
            if mv == "radio":
                if held:
                    ph.release(held)
                    held = ""
                r.setdefault("moves", {})
                vb = str(nw.get("verb", "")).upper()
                dist = nw.get("dist")
                r["moves"]["radio"] = r["moves"].get("radio", 0) + 1
                r.setdefault("radio", set()).add(vb)
                if vb == "ALL STOP":
                    if dist is not None and dist <= 15:
                        ph.send("g radio STOP_STOP 0 0")
                        r["moves"]["stopstop"] = r["moves"].get("stopstop", 0) + 1
                        time.sleep(0.6)
                    time.sleep(0.05)
                    continue
                call = "HOIST_UP" if ("UP" in vb.split() or "TAKE IT UP" in vb or "BOOM UP" in vb) else ("LOWER" if ("DOWN" in vb.split() or "LOWER" in vb) else ("TROLLEY_IN" if vb.endswith(" IN") else "-"))
                want_talk = dist is None or dist > (0 if vb == "DOWN SLOW" else 12)
                wt = nw.get("weight", 0) if "WEIGHT" in vb else 0
                ph.send("g crane 0 0 0 %d" % (1 if want_talk else 0))
                ph.send("g radio %s 1 %s" % (call if (want_talk and not wt) else "-", wt if want_talk else 0))
                time.sleep(0.12)
                continue
            # Hand over hand on a rope: left, right, left...
            if mv == "haul":
                if held:
                    ph.release(held)
                    held = ""
                r.setdefault("moves", {})
                r["moves"]["haul"] = r["moves"].get("haul", 0) + 1
                r["hand"] = -r.get("hand", 1)
                ph.move("haul", r["hand"])
                time.sleep(0.3)
                continue
            # Two-thumb moves and the cone lift: pinch a clamp shut, hold the mesh and slide the
            # chair in, shove the section along, keep to the cone's rising band
            if mv in ("pinch", "chair", "shove", "lift"):
                if held:
                    ph.release(held)
                    held = ""
                r.setdefault("moves", {})
                r["moves"][mv] = r["moves"].get(mv, 0) + 1
                if mv == "pinch":
                    for k in (0.4, 0.8, 1.0):
                        ph.move("pinch", k)
                        time.sleep(0.08)
                    time.sleep(0.3)
                elif mv == "chair":
                    r["chair"] = min(1.0, r.get("chair", 0.0) + 0.1)
                    ph.move("on", 1)
                    ph.move("chair", r["chair"])
                    time.sleep(0.12)
                elif mv == "shove":
                    ph.move("shove", 1)
                    time.sleep(0.4)
                else:
                    ph.move("on", 1)
                    time.sleep(0.12)
                continue
            # A shovelful (dig, throw) and a wave (side to side, kept going: the page pings "g on")
            if mv in ("shovel", "wave"):
                if held:
                    ph.release(held)
                    held = ""
                vk = "A " + str(nw.get("verb", ""))
                r["verbs"][vk] = r["verbs"].get(vk, 0) + 1   # (a move asked is a prompt too)
                r.setdefault("moves", {})
                r["moves"][mv] = r["moves"].get(mv, 0) + 1
                if mv == "shovel":
                    ph.move("shovel", 1)
                    time.sleep(0.6)
                else:
                    ph.move("on", 1)
                    time.sleep(0.12)
                continue
            if mv in ("pump", "stab", "push", "swing", "torque", "twist", "pull"):
                if held:
                    ph.release(held)
                    held = ""
                r.setdefault("moves", {})
                r["moves"][mv] = r["moves"].get(mv, 0) + 1
                if mv == "pump":
                    ph.move("pump", 1)
                    time.sleep(0.25)
                elif mv == "stab":
                    ph.move("stab", 1)
                    time.sleep(0.4)
                elif mv == "twist":
                    # (a nut run down: thumb circles, a quarter turn a packet)
                    ph.move("twist", 1.57)
                    time.sleep(0.1)
                elif mv == "push" or mv == "pull" or (mv in ("swing", "torque") and not nw.get("gold")):
                    ph.move("on", 1)
                    time.sleep(0.12)
                else:
                    ph.move("on", 0)
                    r["moves"][mv + "_gold"] = r["moves"].get(mv + "_gold", 0) + 1
                    time.sleep(0.4)
                continue
            # An R-clip on the move pad (motion.gd CLIP): slide it through the pin, then flick down.
            # The page sends how far the leg's through as the thumb goes right, then the snap.
            if nw.get("move") == "clip":
                if held:
                    ph.release(held)
                    held = ""
                for k in (0.3, 0.65, 1.0):
                    ph.move("clip", k)
                    time.sleep(0.08)
                time.sleep(0.15)
                ph.move("clip", 2)
                r["clips"] = r.get("clips", 0) + 1
                time.sleep(0.5)
                if ph.last.get("now", {}).get("move") != "clip":
                    r["clips_on"] = r.get("clips_on", 0) + 1
                continue
            # The dogman: the landing dial on the phone (the four spots, the load's four legs).
            # Push the stick the way the legs have to go; over the spots, hold A to lower.
            if self.try_cab and self.cabswap is None:
                cab = [e for e in ph.last.get("roster", {}).get("r", []) if e.get("id") == "cab"]
                if cab and cab[0].get("p", 0) == 0:
                    if held:
                        ph.release(held)
                        held = ""
                    ph.stick(0, 0)
                    was = d.get("role", "")
                    ph.swap("cab")
                    ok_in = ph.wait_for(lambda q: q.last.get("card", {}).get("role") == "cab", 6)
                    time.sleep(1.0)
                    ph.swap(was)
                    ok_out = ph.wait_for(lambda q: q.last.get("card", {}).get("role") not in ("cab", None), 6)
                    self.cabswap = (ok_in, ok_out, "%s -> cab -> %s" % (was, ph.last.get("card", {}).get("role")))
                    continue
            dog = ph.last.get("dog", {})
            if dog.get("on") and dog.get("c") and not self.dogcal and dog.get("legs"):
                self.dogcal = self._calibrate_dog(held)
                held = ""
                continue
            if dog.get("on") and dog.get("legs") and dog.get("spots"):
                lx = sum(l[0] for l in dog["legs"]) / 4.0
                ly = sum(l[1] for l in dog["legs"]) / 4.0
                sx = sum(sp[0] for sp in dog["spots"]) / 4.0
                sy = sum(sp[1] for sp in dog["spots"]) / 4.0
                ox, oy = sx - lx, sy - ly
                dist = (ox * ox + oy * oy) ** 0.5
                r["dog"] = True
                if dist > 0.15:
                    if held:
                        ph.release(held)
                        held = ""
                    ph.stick(ox / dist, oy / dist)
                    walking = True
                    r["walks"] += 1
                else:
                    if walking:
                        ph.stick(0, 0)
                        walking = False
                    if held != "A":
                        ph.press("A")
                        held = "A"
                        r["holds"] += 1
                time.sleep(0.1)
                continue
            # The crane cab: the dogger's call as an arrow and how to push
            arrow = nw.get("arrow", "")
            if arrow:
                how = nw.get("verb", "")
                want_btn = "X" if "Hold X" in how else ("A" if "Hold A" in how else "")
                sx, sy = 0.0, 0.0
                if "Stick left" in how:
                    sx = -1.0
                elif "Stick right" in how:
                    sx = 1.0
                elif "Stick up" in how:
                    sy = -1.0
                elif "Stick down" in how:
                    sy = 1.0
                if held and held != want_btn:
                    ph.release(held)
                    held = ""
                if want_btn and not held:
                    ph.press(want_btn)
                    held = want_btn
                    r["holds"] += 1
                ph.stick(sx * 0.6, sy * 0.6)
                walking = sx != 0 or sy != 0
                time.sleep(0.1)
                continue
            # On the boom remote: steer the tip the way the TV shows (the bin, or the low spot)
            bm = d.get("boom")
            if bm and d.get("busy") == "boom":
                st = bm.get("stick", [0, 0])
                # (a thumb nudges it the last half metre: a hint that small sits inside the stick's dead zone)
                mag = (st[0] ** 2 + st[1] ** 2) ** 0.5
                if 0.0 < mag < 0.6 and bm.get("dist", 0) > 0.2:
                    st = [st[0] * 0.6 / mag, st[1] * 0.6 / mag]
                ph.stick(st[0], st[1])
                if not r.get("speed_on"):
                    ph.speed(0.45)
                    r["speed_on"] = True
                walking = True
                r["walks"] += 1
            if cues:
                cu = sorted(cues, key=lambda c: (not c["urgent"], not c["alarm"]))[0]
                stop_word = any(w in cu["verb"].lower() for w in ("let go", "stop"))
                r["verbs"][cu["btn"] + " " + cu["verb"]] = r["verbs"].get(cu["btn"] + " " + cu["verb"], 0) + 1
                if walking and not bm:
                    ph.stick(0, 0)
                    walking = False
                if stop_word:
                    # (the phone says let go: a person lets go)
                    if held:
                        ph.release(held)
                        held = ""
                elif cu["prog"] >= 0:
                    if held != cu["btn"]:
                        if held:
                            ph.release(held)
                        ph.press(cu["btn"])
                        held = cu["btn"]
                        r["holds"] += 1
                else:
                    if held:
                        ph.release(held)
                        held = ""
                    if now - last_tap > 0.5:
                        ph.tap(cu["btn"])
                        last_tap = now
                        r["presses"] += 1
                        last_d = 0.0   # (look again after doing something)
            else:
                if held:
                    ph.release(held)
                    held = ""
                st = d.get("stick")
                if bm and d.get("busy") == "boom":
                    pass
                elif nw.get("btn") == "stick" and nw.get("verb"):
                    # (the phone says push the stick: a person pushes it)
                    ph.stick(0.8, 0.0)
                    walking = True
                    r["verbs"]["stick " + nw["verb"]] = r["verbs"].get("stick " + nw["verb"], 0) + 1
                elif (d.get("go") or (d.get("zone") == "ladder" and d.get("goal"))) and st:
                    # (on a ladder the TV's rung marker says up or down even when the phone's quiet.
                    # The TV's arrow points straight at the spot; a person walks round a wall in
                    # the way. Stood still for 2 s pushing: step off sideways for a moment)
                    pos = d.get("pos") or [0, 0, 0]
                    if self._stuck_pos is None or abs(pos[0] - self._stuck_pos[0]) + abs(pos[2] - self._stuck_pos[2]) > 0.1:
                        self._stuck_pos, self._stuck_t = pos, now
                    if now - self._stuck_t > 2.0:
                        self._side = -self._side
                        ph.stick(-st[1] * self._side, st[0] * self._side)
                        time.sleep(0.9)
                        self._stuck_t = time.time()
                        last_d = 0.0
                    ph.stick(st[0], st[1])
                    walking = True
                    r["walks"] += 1
                else:
                    if walking:
                        ph.stick(0, 0)
                        walking = False
                    r["idle_secs"] += 0.1
            time.sleep(0.1)
        if held:
            ph.release(held)
        ph.stick(0, 0)


def follow(g, rep, phones, secs, until=None):
    stop = threading.Event()
    fs = [Follower(ph, secs, stop) for ph in phones]
    if until == "climb_done" and fs:
        fs[-1].try_cab = True
    for f in fs:
        f.start()
    t0 = time.time()
    while any(f.is_alive() for f in fs):
        time.sleep(1.0)
        if g.proc.poll() is not None:
            stop.set()
        if until == "sign" and any(f.ph.screen == "sign" for f in fs):
            stop.set()
        if until == "climb_done" and time.time() - t0 > 20:
            phases = set(fs[0].seen.keys())
            # (a climb or erection day seen and then left, the run's on to the next pour)
            if phases & {"climb", "mastclimb"} and fs[0].seen and list(fs[0].seen.keys())[-1] not in ("climb", "mastclimb"):
                stop.set()
    for f in fs:
        f.join(5)
    return fs


def summarise(rep, fs):
    for f in fs:
        for phase, r in f.seen.items():
            key = "P%d %s" % (f.ph.p, phase)
            rep.jobs[key] = {
                "roles": sorted(x for x in r["roles"] if x), "secs": round(r["secs"]), "idle_secs": round(r["idle_secs"]),
                "cards": list(r["cards"].values()), "asked": r["verbs"], "presses": r["presses"], "holds": r["holds"],
                "walk_ticks": r["walks"], "covered": r["covered"], "pay": (r["pour1"] or 0) - (r["pour0"] or 0),
                "go": sorted(r["go"])[:12], "now_steps": sorted(r["now_steps"]), "dog": r["dog"], "tag": r["tag"],
                "cab": r["cab"], "cab_calls": sorted(r["arrows"])[:12]}


def t_follow(g, rep, phones, secs):
    fs = follow(g, rep, phones, secs)
    summarise(rep, fs)
    for f in fs:
        play = f.seen.get("pour") or f.seen.get("inspect") or {}
        role = sorted(x for x in play.get("roles", set()) if x)
        asked = len(play.get("verbs", {})) if play else 0
        rep.check(not play or asked > 0 or play.get("covered", 0) == 0, "follow.asked.P%d" % f.ph.p,
                  "P%d (%s) was shown a button to press during the pour" % (f.ph.p, ",".join(role)), "%d prompts" % asked)


def t_climb(g, rep, phones, secs):
    ok = all(ph.wait_for(lambda q: q.screen == "play", 400, 0.5) for ph in phones)
    rep.check(ok, "play.on", "every phone reaches the play screen", [ph.screen for ph in phones])
    # A bot-only seat (the boom op on Spire's climb and install days) is shown but can't be picked
    # (John, 30 Nov: the swap list still offered the pumpy boom op on a climb day)
    a = phones[0]
    if rep.name.startswith("spire_"):
        a.wait_for(lambda q: any(e.get("botseat") for e in q.last.get("roster", {}).get("r", [])), 60, 0.5)
    seats = [e for e in a.last.get("roster", {}).get("r", []) if e.get("botseat")]
    if rep.name.startswith("spire_"):
        rep.check(bool(seats), "swap.botseat.shown", "the swap list marks the climb day's bot-only seat", [e["id"] for e in seats])
    if seats:
        was = a.dbg().get("role")
        a.toasts.clear()
        a.swap(seats[0]["id"])
        time.sleep(0.8)
        rep.check(a.dbg().get("role") == was and any("bot" in t for t in a.toasts), "swap.botseat.refused",
                  "swapping onto the bot-only seat is refused with a toast", a.toasts[-1:] or "no toast")
    fs = follow(g, rep, phones, secs, "climb_done")
    summarise(rep, fs)
    climb_phases = {"climb", "mastclimb"}
    seen_climb = any(set(f.seen) & climb_phases for f in fs)
    rep.check(seen_climb, "climb.reached", "the run reached a climb or erection day while the phones played", sorted(set().union(*[set(f.seen) for f in fs])))
    for f in fs:
        for ph_name in climb_phases & set(f.seen):
            r = f.seen[ph_name]
            cards = list(r["cards"].values())
            stepped = [c for c in cards if len(c.get("steps") or []) > 0]
            rep.check(bool(stepped), "climb.card.P%d" % f.ph.p, "P%d's climb-day ticket has steps (%s)" % (f.ph.p, "; ".join(sorted(set(str(c.get("name")) for c in cards)))),
                      "no card with steps")
            titled = [c["goal"] for c in cards if c.get("goal") and c["goal"] == str(c["goal"]).title() and len(str(c["goal"]).split()) > 2]
            rep.check(not titled, "climb.goal.P%d" % f.ph.p, "P%d's climb-day goal reads as a sentence, not Title Cased" % f.ph.p, titled[:1])
    mvs = {}
    for f in fs:
        for p in climb_phases:
            for k, v in f.seen.get(p, {}).get("moves", {}).items():
                mvs[k] = mvs.get(k, 0) + v
    if mvs:
        rep.note("move pad moves played: " + ", ".join("%s %d" % kv for kv in sorted(mvs.items())))
    if SCENARIOS.get(rep.name, {}).get("pads"):
        rep.check(mvs.get("radio", 0) > 0, "climb.radio_pad", "the dogger's calls came up on the phone's radio pad", mvs)
        rep.check(mvs.get("stopstop", 0) > 0, "climb.radio_stop", "STOP STOP on the pad stopped the column", mvs)
        calls = sorted(set().union(*[set(f.seen.get(p, {}).get("radio", set())) for f in fs for p in climb_phases]))
        rep.note("radio calls asked: " + ", ".join(calls))
    tried = sum(f.seen.get(p, {}).get("clips", 0) for f in fs for p in climb_phases)
    if tried:
        on = sum(f.seen.get(p, {}).get("clips_on", 0) for f in fs for p in climb_phases)
        rep.check(on >= 1 and on * 2 >= tried, "climb.rclip", "the rigger's phone puts R-clips on with the move pad (slide through, flick down)",
                  "%d of %d tries clipped the pin" % (on, tried))
    if any(f.seen.get(p, {}).get("dog") for f in fs for p in climb_phases):
        rep.check(True, "climb.dog", "a dogman's phone showed the crane calls round the stick")
    for f in fs:
        cal = [c for c in f.dogcal if c[0]]
        if not cal:
            continue
        wrong = ["%s lit %s" % (c[0], c[2] or "nothing") for c in cal if c[2] != c[0]]
        rep.check(not wrong, "dog.dial.P%d" % f.ph.p, "pushing the stick at each call on the dogman's dial lights that call", "; ".join(wrong) or ", ".join(c[0] for c in cal))
        moved = [c for c in cal if c[3] is not None]
        back = ["%s (%.2f)" % (c[0], c[3]) for c in moved if c[3] < 0.3]
        if moved:
            rep.check(not back, "dog.moves.P%d" % f.ph.p, "each call moves the load's legs on the dial the way the stick pushed (slew from the crane op's side)",
                      ", ".join("%s %.2f" % (c[0], c[3]) for c in moved) + ("" if not back else " (backwards: %s)" % "; ".join(back)))
        else:
            rep.note("dog: no call moved the load in time to check its direction (crane op slow or the load not up)")
    t_cab_seat(g, rep, fs)
    cabbed = [f for f in fs if any(f.seen.get(p, {}).get("cab") for p in climb_phases)]
    if cabbed:
        rep.check(True, "climb.cab", "the crane cab's phone showed the call arrows (%s)" % ", ".join(sorted(cabbed[0].seen.get("climb", cabbed[0].seen.get("mastclimb", {})).get("arrows", set())))[:200])


def t_cab_seat(g, rep, fs):
    """Spire column climb: the cab is a seat on the swap list, and a phone gets in and back out."""
    for f in fs:
        if f.cabswap:
            ok_in, ok_out, det = f.cabswap
            rep.check(True, "cab.listed", "the crane cab shows on the swap list")
            rep.check(ok_in, "cab.swap", "a phone can swap into the crane cab seat", det)
            rep.check(ok_out, "cab.back", "and swap back out to their own job", det)
            return


class PageDriver(threading.Thread):
    """The real controller page in headless Chromium (page_drive.js) as one more phone."""

    def __init__(self, g, out_dir, name, secs, video, job=""):
        super().__init__(daemon=True)
        self.cmd = ["node", os.path.join(os.path.dirname(os.path.abspath(__file__)), "page_drive.js"),
                    "--url", "http://127.0.0.1:%d/?k=%s" % (g.http, g.code), "--out", os.path.join(out_dir, "page_" + name),
                    "--secs", str(secs), "--name", "phone"] + (["--video"] if video else []) + (["--job", job] if job else [])
        self.result = None

    def run(self):
        try:
            p = subprocess.run(self.cmd, capture_output=True, text=True, timeout=1800)
            last = [ln for ln in p.stdout.splitlines() if ln.startswith("{")]
            self.result = json.loads(last[-1]) if last else {"ok": False, "errors": [p.stderr[-500:]], "checks": []}
        except Exception as e:  # noqa: BLE001
            self.result = {"ok": False, "errors": [repr(e)], "checks": []}


def run_scenario(godot, name, out_dir, page=False, video=False):
    sc = SCENARIOS[name]
    rep = Report(name)
    print("== %s: %s" % (name, sc["about"]), flush=True)
    # (--page: the real page joins as one more phone after the simulated ones; a crew of 6 has
    # one simulated phone fewer, to leave it a seat)
    g = Game(godot, sc["args"], sc["phones"] - (1 if page and sc["phones"] >= 6 else 0), out_dir, name, 1 if page else 0)
    phones = []
    t0 = time.time()
    try:
        if not rep.check(g.wait_ready(), "boot", "the game starts and opens the phone server", g.cmd):
            return rep
        n = sc["phones"] - (1 if page and sc["phones"] >= 6 else 0)
        driver = None
        for t in sc["tests"]:
            if page and driver is None and t != "join":
                driver = PageDriver(g, out_dir, name, min(sc["follow"], 120), video)
                driver.start()
                time.sleep(3.0)
            if g.proc.poll() is not None:
                rep.check(False, "alive", "the game was still running for '%s'" % t, "exit %s" % g.proc.returncode)
                break
            try:
                if t == "join":
                    t_join(g, rep, phones, n)
                elif t == "full":
                    if not page:   # (the page still has to take the last seat)
                        t_full(g, rep, phones, n)
                elif t == "lobby_picks":
                    t_lobby_picks(g, rep, phones, n)
                elif t == "lobby_lock":
                    t_lobby_lock(g, rep, phones, n)
                elif t == "play_basics":
                    t_play_basics(g, rep, phones, n)
                elif t == "pause":
                    t_pause(g, rep, phones, n)
                elif t == "swap":
                    t_swap(g, rep, phones, n)
                elif t == "buzz":
                    t_buzz(g, rep, phones, n)
                elif t == "wallet":
                    t_wallet(g, rep, phones, n)
                elif t == "race":
                    t_race(g, rep, phones, n)
                elif t == "reconnect":
                    t_reconnect_play(g, rep, phones, n)
                elif t == "roam":
                    t_roam(g, rep, phones, n)
                elif t == "sign":
                    t_sign(g, rep, phones, n)
                elif t == "tower":
                    t_tower(g, rep, phones, n)
                elif t == "follow":
                    t_follow(g, rep, phones, sc["follow"])
                elif t == "climb":
                    t_climb(g, rep, phones, sc["follow"])
            except Exception as e:  # (a test that blows up is a failed check, not a dead audit)
                rep.check(False, t + ".crashed", "the '%s' test ran to the end" % t, repr(e))
        if driver is not None:
            driver.join(600)
            res = driver.result or {"checks": [], "errors": ["page driver never finished"]}
            for ok, cid, what, detail in res.get("checks", []):
                rep.check(ok, cid, "(real page, %s) %s" % (res.get("p", "?"), what), detail)
            if not res.get("checks"):
                rep.check(False, "page.run", "the real page driver ran", res.get("errors"))
            rep.note("real page: asked %s, %s taps, %s holds%s" % (json.dumps(res.get("asked", {}))[:300], res.get("presses"), res.get("holds"),
                                                                   (", video " + res["video"]) if res.get("video") else ""))
        errs = g.errors()
        rep.check(not errs, "errors", "no script errors in the game's log while the phones played", errs[:3])
    finally:
        for ph in phones:
            ph.close()
        g.stop()
        rep.secs = round(time.time() - t0)
        with open(os.path.join(out_dir, name + ".json"), "w") as f:
            json.dump({"scenario": name, "about": sc["about"], "secs": rep.secs, "checks": rep.checks, "notes": rep.notes,
                       "jobs": rep.jobs, "phone_logs": {("P%d" % ph.p): ph.log[-400:] for ph in phones}}, f, indent=1, default=list)
    return rep


def write_report(reps, out_dir):
    lines = ["# Phone controller audit", "",
             "Simulated phones (tools/phone/fakephone.py) on headless games started with `--phonetest`.", ""]
    for rep in reps:
        bad = rep.failed
        lines.append("## %s: %s (%d/%d checks pass, %ss)" % (rep.name, "PASS" if not bad else "FAIL", len(rep.checks) - len(bad), len(rep.checks), getattr(rep, "secs", "?")))
        lines.append("")
        lines.append(SCENARIOS[rep.name]["about"])
        lines.append("")
        for ok, cid, what, detail in rep.checks:
            lines.append("- %s `%s` %s%s" % ("✅" if ok else "❌", cid, what, (" — " + detail) if (detail and not ok) else ""))
        for n in rep.notes:
            lines.append("- note: " + n)
        if rep.jobs:
            lines.append("")
            lines.append("| Phone, phase | Job | Secs (idle) | Buttons it was asked for | Taps / holds / walk | Covered | Pay |")
            lines.append("| --- | --- | --- | --- | --- | --- | --- |")
            for k, j in rep.jobs.items():
                asked = ", ".join("%s ×%d" % (v, c) for v, c in sorted(j["asked"].items(), key=lambda x: -x[1])[:5]) or "none"
                extra = []
                if j["dog"]:
                    extra.append("dog calls")
                if j["tag"]:
                    extra.append("tag gauge")
                if j["cab"]:
                    extra.append("cab arrows")
                lines.append("| %s | %s | %s (%s) | %s%s | %d / %d / %d | %d | $%d |" % (
                    k, ",".join(j["roles"]), j["secs"], j["idle_secs"], asked.replace("|", "/"), (" · " + ", ".join(extra)) if extra else "",
                    j["presses"], j["holds"], j["walk_ticks"], j["covered"], j["pay"]))
        lines.append("")
    path = os.path.join(out_dir, "report.md")
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")
    return path


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("scenarios", nargs="*", default=["quick"])
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--out", default=os.environ.get("PHONE_AUDIT_OUT", "/tmp/phone-audit"))
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--page", action="store_true", help="the last phone is the real controller page in Chromium (needs node + Playwright)")
    ap.add_argument("--video", action="store_true", help="with --page: record the phone's screen")
    ap.add_argument("--parallel", type=int, default=1, help="scenarios at once (2 at most on 4 cores)")
    a = ap.parse_args()
    if a.list:
        for k, v in SCENARIOS.items():
            print("%-18s %s" % (k, v["about"]))
        return 0
    names = list(SCENARIOS) if a.scenarios == ["all"] else a.scenarios
    for nm in names:
        if nm not in SCENARIOS:
            print("unknown scenario " + nm)
            return 2
    os.makedirs(a.out, exist_ok=True)
    reps = []
    if a.parallel > 1:
        from concurrent.futures import ThreadPoolExecutor
        with ThreadPoolExecutor(a.parallel) as ex:
            reps = list(ex.map(lambda nm: run_scenario(a.godot, nm, a.out, a.page, a.video), names))
    else:
        for nm in names:
            reps.append(run_scenario(a.godot, nm, a.out, a.page, a.video))
    path = write_report(reps, a.out)
    bad = sum(len(r.failed) for r in reps)
    print("\nreport: %s  (%d failed check%s)" % (path, bad, "" if bad == 1 else "s"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
