// English draughts (8x8) engine, side 0. Top of the engine: the board and search live
// in ck_search, the candidate evaluators in ck_cand, the move application in ck_apply,
// the random numbers in ck_lfsr.
//
// Rules: 12 men per side on dark squares. Men move diagonally forward, kings in all
// four directions. Capturing is mandatory. A capture may be followed by another capture
// of the same piece in the same turn. A man on the back row is crowned and its turn ends.
// Win: the rival has no pieces. Loss: no pieces or no legal move. Draw: 400 sub-moves.
//
// Choice (Monte Carlo): for each legal sub-move, play 20 random rollouts of 7 plies.
// Rollouts alternate sides, starting with the rival. Score = our captures minus the
// rival's captures, plus 1 per rollout for a capture by the candidate. Best wins.
//
// Protocol per clock: out_valid=1 -> a sub-move (out_from -> out_to, out_mid if out_jump)
// was made; out_end=1 -> this turn is over (may come with out_valid, or alone).
// The rival's sub-moves come in on opp_*; opp_end=1 hands the turn to us.
module ck_engine #(
    parameter [15:0] SEED       = 16'hACE1,  // LFSR seed, must be nonzero
    parameter        START_TURN = 1          // 1: this engine moves first
) (
    input             clk,
    input             rst_n,
    input             opp_valid,
    input      [4:0]  opp_from,
    input      [4:0]  opp_to,
    input             opp_jump,
    input      [4:0]  opp_mid,
    input             opp_end,
    output            out_valid,
    output     [4:0]  out_from,
    output     [4:0]  out_to,
    output     [4:0]  out_mid,
    output            out_jump,
    output            out_end,
    output            my_turn,
    output            game_over,
    output            won,
    output            draw
);

    ck_search #(.SEED(SEED), .START_TURN(START_TURN)) u_search (
        .clk(clk), .rst_n(rst_n),
        .opp_valid(opp_valid), .opp_from(opp_from), .opp_to(opp_to),
        .opp_jump(opp_jump), .opp_mid(opp_mid), .opp_end(opp_end),
        .out_valid(out_valid), .out_from(out_from), .out_to(out_to),
        .out_mid(out_mid), .out_jump(out_jump), .out_end(out_end),
        .my_turn(my_turn), .game_over(game_over), .won(won), .draw(draw));

endmodule
