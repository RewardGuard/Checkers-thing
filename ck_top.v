// Top level for the playable harness: the Monte Carlo engine (side 0). Its opp_*
// inputs carry the human's sub-moves from the C++ harness.
module ck_top (
    input             clk,
    input             rst_n,
    input             hv,
    input      [4:0]  hf,
    input      [4:0]  ht,
    input             hj,
    input      [4:0]  hm,
    input             hend,
    output            ov,
    output     [4:0]  of,
    output     [4:0]  ot,
    output     [4:0]  om,
    output            oj,
    output            oe,
    output            my_turn,
    output            game_over,
    output            won,
    output            draw
);
ck_engine E (
    .clk(clk), .rst_n(rst_n),
    .opp_valid(hv), .opp_from(hf), .opp_to(ht), .opp_jump(hj), .opp_mid(hm), .opp_end(hend),
    .out_valid(ov), .out_from(of), .out_to(ot), .out_mid(om), .out_jump(oj), .out_end(oe),
    .my_turn(my_turn), .game_over(game_over), .won(won), .draw(draw));
endmodule
