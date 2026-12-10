// Candidate evaluator: is the move "adjacent square d of square sq" legal for the
// mover, and is it a step or a jump?
//   am/ak: mover's men/kings, bm/bk: the other side's men/kings
//   k = sq*4 + d, ms = 1 when the mover is side 1 (moves toward row 7)
//   ev = {valid, jump, to[4:0], mid[4:0]}; mid = the adjacent square
module ck_cand (
    input  wire [31:0] am,
    input  wire [31:0] ak,
    input  wire [31:0] bm,
    input  wire [31:0] bk,
    input  wire [6:0]  k,
    input  wire        ms,
    output wire [11:0] ev
);
`include "ck_tables.vh"

    wire [4:0]  sq   = k[6:2];
    wire [1:0]  d    = k[1:0];
    wire [5:0]  t1   = stp(k);
    wire [5:0]  t2   = jmp(k);
    wire [31:0] occ  = am | ak | bm | bk;
    wire        mine = am[sq] | ak[sq];
    // men move forward only: side 0 uses d = 0,1 and side 1 uses d = 2,3
    wire        dok  = ak[sq] | (ms ? d[1] : ~d[1]);
    wire        vs   = dok && (t1 != 6'd63) && !occ[t1[4:0]];
    wire        vj   = dok && (t1 != 6'd63) && (t2 != 6'd63) &&
                       (bm[t1[4:0]] | bk[t1[4:0]]) && !occ[t2[4:0]];

    assign ev = {mine && (vs || vj), vj, (vj ? t2[4:0] : t1[4:0]), t1[4:0]};

endmodule
