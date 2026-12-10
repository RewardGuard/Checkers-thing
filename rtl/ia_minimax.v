// AI adapter. Keeps the name of the module the top file expects. Wraps the Monte Carlo
// draughts engine (ck_engine, side 0 = the AI). Coordinates: the top uses 64 squares
// (row*8+col); the engine uses its 32 dark squares, rotated 180 degrees (see ck_map.vh),
// so the AI's moves go down the top's board, as in the original design.
//
// Human sub-moves go in with hv/hfrom/hto/hmid/hjump/hend (one cycle, 64-square indices)
// and reach the engine's board. The AI's sub-moves come out as ia_valid/ia_from/ia_to/
// ia_mid/ia_jump (64-square indices); ia_end=1 hands the turn back to the human.
module ia_minimax (
    input  wire       clk,
    input  wire       rst,           // active high, like the top
    input  wire       hv,
    input  wire [5:0] hfrom,
    input  wire [5:0] hto,
    input  wire [5:0] hmid,
    input  wire       hjump,
    input  wire       hend,
    output wire       ia_valid,
    output wire [5:0] ia_from,
    output wire [5:0] ia_to,
    output wire [5:0] ia_mid,
    output wire       ia_jump,
    output wire       ia_end,
    output wire       ia_over,
    output wire       ia_won,
    output wire       ia_draw
);
`include "ck_map.vh"

    wire [4:0] ef, et, em;
    wire       ev, ej, ee;

    ck_engine #(.SEED(16'hACE1), .START_TURN(0)) u_engine (
        .clk(clk), .rst_n(~rst),
        .opp_valid(hv),
        .opp_from(map64to32(hfrom)),
        .opp_to(map64to32(hto)),
        .opp_jump(hjump),
        .opp_mid(map64to32(hmid)),
        .opp_end(hend),
        .out_valid(ev), .out_from(ef), .out_to(et), .out_mid(em), .out_jump(ej), .out_end(ee),
        .my_turn(), .game_over(ia_over), .won(ia_won), .draw(ia_draw));

    assign ia_valid = ev;
    assign ia_from  = map32to64(ef);
    assign ia_to    = map32to64(et);
    assign ia_mid   = map32to64(em);
    assign ia_jump  = ej;
    assign ia_end   = ee;

endmodule
