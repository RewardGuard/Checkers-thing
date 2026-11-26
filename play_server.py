#!/usr/bin/env python3
"""Browser front end for the Verilog draughts engine.

Runs ./ck_harness (built from ck_top.v + ck_engine.v + ck_main.cpp) and serves an 8x8
board at http://localhost:8000 . You are BLUE (side 1, starts on the top rows and moves
down). The engine is RED (side 0, moves first and moves up).

Rules come from ck_rules.py. The Verilog engine plays its own turns; every move it
makes is checked against those rules.
"""
import json
import os
import subprocess
import threading
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from pathlib import Path

import ck_rules as R

HERE = Path(__file__).resolve().parent
PORT = int(os.environ.get("PORT", "8000"))
MAX_SUBS = 400   # draw, same as the engine

lock = threading.Lock()
proc = None
state = {}


def new_game():
    global proc, state
    if proc:
        proc.kill()
    proc = subprocess.Popen([str(HERE / "ck_harness")], stdin=subprocess.PIPE,
                            stdout=subprocess.PIPE, text=True, bufsize=1)
    state = {"board": R.initial_board(), "turn": "E", "winner": None,
             "cont": None, "last": [], "subs": 0, "problem": None}
    read_engine()


def read_engine():
    """Play the engine's turn: apply its sub-moves until the harness hands over."""
    last = []
    while True:
        line = proc.stdout.readline()
        if not line:
            state["winner"] = "error"
            break
        parts = line.split()
        if not parts:
            continue
        if parts[0] == "E" and parts[1] != "-":
            f, t, jump, mid = int(parts[1]), int(parts[2]), parts[3] == "1", int(parts[4])
            legal = {(a, b, c) for a, b, c, _ in
                     R.legal_moves(state["board"], 0, state.get("cont_e"))}
            if (f, t, jump) not in legal:
                state["problem"] = f"engine played an illegal move {f}->{t}"
            state["board"], crowned = R.apply(state["board"],
                                              (f, t, jump, mid if jump else None), 0)
            state["subs"] += 1
            state["cont_e"] = t if (jump and not crowned) else None
            last.append([f, t])
        elif parts[0] == "E":
            state["cont_e"] = None
        elif parts[0] == "TURN":
            break
        elif parts[0] == "END":
            state["winner"] = {"1": "engine", "0": "human", "2": "draw"}[parts[1]]
            break
    state["cont_e"] = None
    state["last"] = last
    if state["winner"] is None:
        if not R.legal_moves(state["board"], 1):
            state["winner"] = "engine"
            state["turn"] = "over"
        else:
            state["turn"] = "H"
            state["cont"] = None
    else:
        state["turn"] = "over"


def send(line):
    proc.stdin.write(line + "\n")
    proc.stdin.flush()


def human_moves():
    if state["turn"] != "H":
        return []
    return [list(m) for m in R.legal_moves(state["board"], 1, state["cont"])]


def do_move(f, t):
    legal = {(a, b): (j, m) for a, b, j, m in human_moves()}
    if (f, t) not in legal:
        return False
    jump, mid = legal[(f, t)]
    state["board"], crowned = R.apply(state["board"], (f, t, jump, mid), 1)
    state["subs"] += 1
    m = 0 if mid is None else mid
    if R.count(state["board"], 0) == 0 or state["subs"] >= MAX_SUBS:
        send(f"M {f} {t} {int(jump)} {m} 1")
        read_engine()
        return True
    more = jump and not crowned and R.legal_moves(state["board"], 1, t)
    if more:
        send(f"M {f} {t} {int(jump)} {m} 0")
        state["cont"] = t
        state["last"] = []
    else:
        send(f"M {f} {t} {int(jump)} {m} 1")
        read_engine()
    return True


def do_end():
    if state["turn"] != "H" or state["cont"] is None:
        return False
    send("X")
    read_engine()
    return True


def view():
    return {
        "squares": [list(p) for p in R.SQUARES],
        "board": state["board"],
        "turn": state["turn"],
        "winner": state["winner"],
        "problem": state.get("problem"),
        "moves": human_moves(),
        "cont": state["cont"],
        "last": state["last"],
        "subs": state["subs"],
    }


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def _json(self, obj, code=200):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            body = (HERE / "index.html").read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        elif self.path == "/api/state":
            with lock:
                self._json(view())
        else:
            self.send_error(404)

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        data = json.loads(self.rfile.read(length) or b"{}")
        with lock:
            if self.path == "/api/move":
                ok = do_move(int(data["from"]), int(data["to"]))
            elif self.path == "/api/end":
                ok = do_end()
            elif self.path == "/api/new":
                new_game()
                ok = True
            else:
                self.send_error(404)
                return
            self._json({"ok": ok, **view()})


def main():
    with lock:
        new_game()
    try:
        server = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    except OSError:
        print(f"El puerto {PORT} ya está en uso. Si ya hay un servidor de damas, abre "
              f"http://localhost:{PORT}. Si no, usa otro puerto: PORT=8001 python3 play_server.py")
        return
    print(f"open http://localhost:{PORT}")
    server.serve_forever()


if __name__ == "__main__":
    main()
