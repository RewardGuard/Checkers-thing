"""English draughts rules (8x8), independent of the Verilog. Used by the server and to
check every move the engine makes.

Board: list of 32 ints. 0 empty, 1 side-0 man, 2 side-0 king, 3 side-1 man, 4 side-1 king.
Side 0 is the engine (moves toward row 0), side 1 is the human (moves toward row 7).
Squares are numbered 0..31 as in gen_tables.py.
"""
from gen_tables import build, INVALID

SQUARES, STP, JMP, PROM0, PROM1, START0, START1 = build()
N = 32
ROW = [r for r, c in SQUARES]


def owner(p):
    return None if p == 0 else (0 if p in (1, 2) else 1)


def is_king(p):
    return p in (2, 4)


def initial_board():
    b = [0] * N
    for i in range(N):
        if (START0 >> i) & 1:
            b[i] = 1
        if (START1 >> i) & 1:
            b[i] = 3
    return b


def dir_ok(piece, d):
    if is_king(piece):
        return True
    side = owner(piece)
    return d >= 2 if side == 1 else d < 2


def captures_from(board, sq, cont=None):
    """Jumps of the piece on sq. Returns [(to, mid, d)]."""
    p = board[sq]
    side = owner(p)
    out = []
    for d in range(4):
        if not dir_ok(p, d):
            continue
        mid = STP[sq * 4 + d]
        land = JMP[sq * 4 + d]
        if mid == INVALID or land == INVALID:
            continue
        if owner(board[mid]) == (1 - side) and board[mid] != 0 and board[land] == 0:
            out.append((land, mid))
    return out


def moves_from(board, sq):
    p = board[sq]
    out = []
    for d in range(4):
        if not dir_ok(p, d):
            continue
        t = STP[sq * 4 + d]
        if t != INVALID and board[t] == 0:
            out.append((sq, t, False, None))
    return out


def legal_moves(board, side, cont=None):
    """Legal sub-moves for side. cont = square of a piece in the middle of a capture chain."""
    own = [i for i in range(N) if board[i] != 0 and owner(board[i]) == side]
    if cont is not None:
        jumps = [(cont, to, True, mid) for to, mid in captures_from(board, cont)]
        return jumps
    jumps = []
    for sq in own:
        for to, mid in captures_from(board, sq):
            jumps.append((sq, to, True, mid))
    if jumps:
        return jumps            # capture is mandatory
    quiet = []
    for sq in own:
        quiet.extend(moves_from(board, sq))
    return quiet


def apply(board, move, side):
    """Play one sub-move. Returns (new_board, crowned)."""
    f, t, jump, mid = move
    b = list(board)
    p = b[f]
    b[f] = 0
    if jump:
        b[mid] = 0
    crowned = False
    if not is_king(p) and ((side == 0 and t in PROM0_SET) or (side == 1 and t in PROM1_SET)):
        p = 2 if side == 0 else 4
        crowned = True
    b[t] = p
    return b, crowned


PROM0_SET = {i for i in range(N) if (PROM0 >> i) & 1}
PROM1_SET = {i for i in range(N) if (PROM1 >> i) & 1}


def count(board, side):
    return sum(1 for p in board if p and owner(p) == side)


def mid_of(f, t):
    """Square jumped between f and t (diagonal two steps), or None for a step."""
    fr, fc = SQUARES[f]
    tr, tc = SQUARES[t]
    if abs(tr - fr) != 2:
        return None
    mr, mc = (fr + tr) // 2, (fc + tc) // 2
    for i, (r, c) in enumerate(SQUARES):
        if (r, c) == (mr, mc):
            return i
    return None
