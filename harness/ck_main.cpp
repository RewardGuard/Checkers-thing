// Command-line harness around the draughts engine.
//
// stdout (one event per line):
//   "E from to jump mid end"  engine sub-move; jump/mid are meaningful when jump=1
//   "E - - - - 1"             engine ends its turn without a move
//   "TURN H"                  human's turn
//   "END r"                   game over: r = 1 engine wins, 0 human wins, 2 draw
// stdin (one command per line):
//   "M from to jump mid end"  human sub-move; end=1 ends the turn
//   "X"                       human ends the turn without moving
#include "Vck_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>

static Vck_top *top;

static void tick() {
    top->clk = 0;
    top->eval();
    top->clk = 1;
    top->eval();
}

static void engine_event() {
    if (top->ov) {
        printf("E %d %d %d %d %d\n", top->of, top->ot, top->oj, top->om, top->oe);
    } else if (top->oe) {
        printf("E - - - - 1\n");
    }
}

int main(int argc, char **argv) {
    Verilated::commandArgs(argc, argv);
    top = new Vck_top;
    top->hv = 0; top->hf = 0; top->ht = 0; top->hj = 0; top->hm = 0; top->hend = 0;
    top->rst_n = 0;
    tick();
    tick();
    top->rst_n = 1;
    top->eval();

    char line[128];
    for (;;) {
        tick();  // settle
        while (top->my_turn && !top->game_over) {
            tick();
            engine_event();
            fflush(stdout);
        }
        tick();  // settle game_over after the engine's last move
        if (top->game_over) {
            printf("END %d\n", top->draw ? 2 : (top->won ? 1 : 0));
            fflush(stdout);
            break;
        }
        printf("TURN H\n");
        fflush(stdout);
        for (;;) {
            if (!fgets(line, sizeof line, stdin)) return 0;
            int f, t, j, m, e;
            if (sscanf(line, "M %d %d %d %d %d", &f, &t, &j, &m, &e) == 5) {
                top->hv = 1;
                top->hf = f;
                top->ht = t;
                top->hj = j ? 1 : 0;
                top->hm = m;
                top->hend = 0;
                tick();
                top->hv = 0;
                top->eval();
                if (e) {
                    top->hend = 1;
                    tick();
                    top->hend = 0;
                    top->eval();
                    break;
                }
            } else if (line[0] == 'X') {
                top->hend = 1;
                tick();
                top->hend = 0;
                top->eval();
                break;
            }
        }
    }
    delete top;
    return 0;
}
