"""A simulated phone controller for Pour Decisions test runs.

It talks to the game exactly the way the real controller page does
(scripts/controller_page.gd), over the same WebSocket, with the same text
messages (scripts/phones.gd lists them). Python standard library only, so it
runs anywhere python3 does (CI included).

    from fakephone import Phone
    ph = Phone("P-test-1", code="1234", port=8081)
    ph.connect()                 # says hello; ph.p is the P number it got
    ph.pick("poker"); ph.lock()
    ph.tap("A"); ph.hold("X", 1.5); ph.stick(1, 0)
    ph.dbg()                     # the game's own view of this phone's chibi
    ph.last["card"]              # the newest message of each kind

The game must be started with `--phonetest` for joins and "dbg"
(scripts/phone_test.gd).
"""
import base64
import json
import os
import socket
import struct
import threading
import time


class Closed(Exception):
    pass


class Phone:
    def __init__(self, token, code, port=8081, host="127.0.0.1", name=""):
        self.token = token
        self.code = code
        self.port = port
        self.host = host
        self.name = name or token
        self.sock = None
        self.p = 0                 # P number the game gave this phone
        self.colour = ""
        self.last = {}             # message kind -> newest (JSON dicts, and "c" cues as a list)
        self.log = []              # (time, "in"/"out", text) for the report
        self.ute_set = None        # the wallet's turning ute set being sent ({key, n, got, t0, t1, bytes})
        self.ute_sets = []
        self.raw = []              # non-JSON texts received ("code", "full", "t ...", ...)
        self.toasts = []
        self.cue_text = ""
        self.closed = False
        self._lock = threading.Lock()
        self._dbg_evt = threading.Event()
        self._buf = b""
        self._reader = None
        self.t0 = time.time()

    # ------------------------------------------------------------ socket
    def open_socket(self, timeout=10.0):
        s = socket.create_connection((self.host, self.port), timeout=timeout)
        key = base64.b64encode(os.urandom(16)).decode()
        req = (f"GET / HTTP/1.1\r\nHost: {self.host}:{self.port}\r\nUpgrade: websocket\r\n"
               f"Connection: Upgrade\r\nSec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n")
        s.sendall(req.encode())
        head = b""
        while b"\r\n\r\n" not in head:
            chunk = s.recv(4096)
            if not chunk:
                raise Closed("handshake closed")
            head += chunk
        line = head.split(b"\r\n", 1)[0]
        if b" 101 " not in line:
            raise Closed("handshake refused: %r" % line)
        self._buf = head.split(b"\r\n\r\n", 1)[1]
        s.settimeout(None)
        self.sock = s
        self.closed = False
        self._reader = threading.Thread(target=self._read_loop, daemon=True)
        self._reader.start()

    def connect(self, wait=8.0, code=None):
        """Opens the socket and says hello. Returns the P number (0 if refused)."""
        self.open_socket()
        self.send("hello %s %s" % (self.token, self.code if code is None else code))
        end = time.time() + wait
        while time.time() < end and self.p == 0 and not self.closed:
            if any(r in ("full", "code") for r in self.raw):
                break
            time.sleep(0.05)
        return self.p

    def close(self):
        if self.sock is None:
            return
        try:
            self._send_frame(0x8, b"")
        except OSError:
            pass
        try:
            self.sock.close()
        except OSError:
            pass
        self.closed = True
        self.sock = None

    def _send_frame(self, op, data):
        mask = os.urandom(4)
        n = len(data)
        if n < 126:
            hdr = struct.pack("!BB", 0x80 | op, 0x80 | n)
        elif n < 65536:
            hdr = struct.pack("!BBH", 0x80 | op, 0x80 | 126, n)
        else:
            hdr = struct.pack("!BBQ", 0x80 | op, 0x80 | 127, n)
        body = bytes(b ^ mask[i % 4] for i, b in enumerate(data))
        with self._lock:
            self.sock.sendall(hdr + mask + body)

    def send(self, text):
        if self.sock is None or self.closed:
            return
        self.log.append((round(time.time() - self.t0, 2), "out", text))
        try:
            self._send_frame(0x1, text.encode())
        except OSError:
            self.closed = True

    def _recv_exact(self, n):
        while len(self._buf) < n:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise Closed("socket closed")
            self._buf += chunk
        out, self._buf = self._buf[:n], self._buf[n:]
        return out

    def _read_loop(self):
        try:
            msg = b""
            while True:
                b1, b2 = self._recv_exact(2)
                op = b1 & 0x0F
                n = b2 & 0x7F
                if n == 126:
                    n = struct.unpack("!H", self._recv_exact(2))[0]
                elif n == 127:
                    n = struct.unpack("!Q", self._recv_exact(8))[0]
                if b2 & 0x80:
                    m = self._recv_exact(4)
                    data = bytes(x ^ m[i % 4] for i, x in enumerate(self._recv_exact(n)))
                else:
                    data = self._recv_exact(n)
                if op == 0x8:
                    break
                if op == 0x9:
                    self._send_frame(0xA, data)
                    continue
                if op in (0x0, 0x1, 0x2):
                    msg += data
                    if b1 & 0x80:
                        self._on_text(msg.decode("utf-8", "replace"))
                        msg = b""
        except (Closed, OSError, ValueError):
            pass
        self.closed = True

    # ------------------------------------------------------------ what the game sends
    def _on_text(self, d):
        if d.startswith("U "):
            # (the wallet's turning ute: a set of angles, sent once, that the phone spins through)
            parts = d.split(" ")
            self.ute_set = {"key": parts[1], "n": int(parts[2]), "got": set(), "t0": time.time(), "t1": None}
            self.ute_sets.append(self.ute_set)
            self.log.append((round(time.time() - self.t0, 2), "in", d))
            return
        if d.startswith("u "):
            st = self.ute_set
            if st is not None:
                st["got"].add(int(d.split(" ", 2)[1]))
                if len(st["got"]) == st["n"] and st["t1"] is None:
                    st["t1"] = time.time()
                st["bytes"] = st.get("bytes", 0) + len(d)
            return
        self.log.append((round(time.time() - self.t0, 2), "in", d if len(d) < 2000 else d[:2000] + "..."))
        if d.startswith("J "):
            try:
                j = json.loads(d[2:])
            except ValueError:
                return
            kind = j.get("t", "?")
            if kind == "state" and j.get("s") == "sign":
                kind = "state"
            self.last[kind] = j
            if kind == "toast":
                self.toasts.append(j.get("msg", ""))
            if kind == "dbg":
                self._dbg_evt.set()
            return
        parts = d.split(" ")
        if parts[0] == "p" and len(parts) >= 3:
            self.p = int(parts[1])
            self.colour = parts[2]
        elif parts[0] == "c":
            self.cue_text = parts[1] if len(parts) > 1 else ""
            self.last["c"] = self.cues()
        elif parts[0] == "t" and len(parts) >= 2:
            self.token = parts[1]
        self.raw.append(d)

    def cues(self):
        """The buttons the game is asking this phone for: [{btn, verb, prog, urgent, gold, alarm}]."""
        out = []
        for item in (self.cue_text.split(",") if self.cue_text else []):
            f = item.split(":")
            if len(f) < 6:
                continue
            out.append({"btn": f[0], "verb": f[1].replace("_", " "), "prog": float(f[2]),
                        "urgent": f[3] == "1", "gold": float(f[4]), "alarm": f[5] == "1"})
        return out

    @property
    def screen(self):
        return self.last.get("state", {}).get("s", "")

    def dbg(self, wait=3.0):
        """Asks the game what it did with this phone's input (test runs only)."""
        self._dbg_evt.clear()
        self.send("dbg")
        self._dbg_evt.wait(wait)
        return self.last.get("dbg", {})

    def wait_for(self, test, timeout=10.0, step=0.1):
        end = time.time() + timeout
        while time.time() < end:
            try:
                if test(self):
                    return True
            except (KeyError, TypeError, IndexError):
                pass
            if self.closed:
                return False
            time.sleep(step)
        return False

    # ------------------------------------------------------------ what a thumb does
    def stick(self, x, y):
        self.send("m %.2f %.2f" % (x, y))

    def press(self, b):
        self.send("d " + b)

    def release(self, b):
        self.send("u " + b)

    def tap(self, b, ms=120):
        self.press(b)
        time.sleep(ms / 1000.0)
        self.release(b)

    def hold(self, b, secs):
        self.press(b)
        time.sleep(secs)
        self.release(b)

    def menu(self):
        self.send("d MENU")

    def move(self, kind, value):
        """The move pad (motion.gd): what the page sends while a thumb does a move."""
        self.send("g %s %.3f" % (kind, value))

    def pick(self, role):
        self.send("pick " + role)

    def lock(self):
        self.send("lock")

    def unlock(self):
        self.send("unlock")

    def char(self, d=1):
        self.send("char %d" % d)

    def swap(self, role):
        self.send("swap " + role)

    def speed(self, v):
        self.send("pd %.2f 0" % v)
