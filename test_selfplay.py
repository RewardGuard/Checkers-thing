#!/usr/bin/env python3
"""Self-play check: the Verilog engine against a random human (Python rules).

Every engine sub-move is checked against ck_rules.legal_moves. Any illegal move,
missing capture or stuck turn is reported. Usage: test_selfplay.py [games] [seed]
"""
import random
import subprocess
import sys
from pathlib import Path

import ck_rules as R

HERE = Path(__file__).resolve().parent


def pick(rng, board, moves, policy):
    if policy == 'greedy':
        crown = [m for m in moves if m[1] in R.PROM1_SET]
        if crown:
            return rng.choice(crown)
    return rng.choice(moves)


def play(seed, max_subs=400, policy='random'):
    rng = random.Random(seed)
    board = R.initial_board()
    proc = subprocess.Popen([str(HERE / "ck_harness")], stdin=subprocess.PIPE,
                            stdout=subprocess.PIPE, text=True, bufsize=1)
    errors = []
    engine_subs = human_subs = 0
    result = None
    cont_e = None            # engine's chain square
    cont_h = None
    turns = 0

    def read_engine():
        nonlocal board, cont_e, engine_subs, result
        while True:
            line = proc.stdout.readline()
            if not line:
                errors.append("harness closed")
                result = "error"
                return None
            parts = line.split()
            if parts[0] == "TURN":
                return "TURN"
            if parts[0] == "END":
                result = {"1": "engine", "0": "human", "2": "draw"}[parts[1]]
                return "END"
            if parts[0] != "E":
                continue
            if parts[1] == "-":
                # end-only event: the engine must have no capture left in its chain
                if cont_e is not None and R.legal_moves(board, 0, cont_e):
                    errors.append(f"engine ended a chain early at {cont_e}")
                if cont_e is None and R.legal_moves(board, 0):
                    errors.append("engine passed with a legal move")
                cont_e = None
                continue
            f, t, jump, mid = int(parts[1]), int(parts[2]), parts[3] == "1", int(parts[4])
            legal = R.legal_moves(board, 0, cont_e)
            key = (f, t, jump)
            if key not in {(a, b, c) for a, b, c, _ in legal}:
                errors.append(f"illegal engine move {f}->{t} jump={jump} cont={cont_e}")
            if jump and R.mid_of(f, t) != mid:
                errors.append(f"wrong jumped square {mid} for {f}->{t}")
            board, crowned = R.apply(board, (f, t, jump, mid if jump else None), 0)
            engine_subs += 1
            cont_e = t if (jump and not crowned) else None

    def send(line):
        proc.stdin.write(line + "\n")
        proc.stdin.flush()

    state = read_engine()
    while state == "TURN" and engine_subs + human_subs < max_subs:
        turns += 1
        cont_h = None
        while True:
            moves = R.legal_moves(board, 1, cont_h)
            if not moves:
                # human cannot move: engine wins (the server does the same)
                result = "engine (human stuck)"
                break
            f, t, jump, mid = pick(rng, board, moves, policy)
            board, crowned = R.apply(board, (f, t, jump, mid), 1)
            human_subs += 1
            more = jump and not crowned and R.legal_moves(board, 1, t)
            if more and rng.random() < 0.5:
                send(f"M {f} {t} {int(jump)} {mid if mid is not None else 0} 0")
                cont_h = t
                continue
            send(f"M {f} {t} {int(jump)} {mid if mid is not None else 0} 1")
            break
        if result is not None:
            break
        state = read_engine()
    if result is None:
        result = f"unfinished after {engine_subs + human_subs} sub-moves"
    if state == "END" or result:
        pass
    proc.kill()
    return {"result": result, "turns": turns, "engine_subs": engine_subs,
            "human_subs": human_subs, "errors": errors,
            "engine_pieces": R.count(board, 0), "human_pieces": R.count(board, 1)}


def main():
    games = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    seed0 = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    policy = sys.argv[3] if len(sys.argv) > 3 else 'random'
    for g in range(games):
        r = play(seed0 + g, policy=policy)
        print(f"game {seed0 + g}: {r['result']}  turns={r['turns']} "
              f"engine_subs={r['engine_subs']} human_subs={r['human_subs']} "
              f"pieces engine={r['engine_pieces']} human={r['human_pieces']} "
              f"errors={len(r['errors'])}", flush=True)
        for e in r["errors"][:5]:
            print("   ", e)


if __name__ == "__main__":
    main()
