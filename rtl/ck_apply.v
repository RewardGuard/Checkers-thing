// Play one sub-move. The mover owns am/ak, the other side owns bm/bk.
// Output is {am', ak', bm', bk'}. A man on its last row becomes a king.
//   ms = 1 when the mover is side 1, f = from, t = to, md = jumped square, jp = jump
module ck_apply (
    input  wire [31:0]  am,
    input  wire [31:0]  ak,
    input  wire [31:0]  bm,
    input  wire [31:0]  bk,
    input  wire         ms,
    input  wire [4:0]   f,
    input  wire [4:0]   t,
    input  wire [4:0]   md,
    input  wire         jp,
    output wire [127:0] res
);
`include "ck_tables.vh"

    wire        pr    = ms ? PROM1[t] : PROM0[t];
    wire [31:0] nm0   = am & ~(32'd1 << f);
    wire [31:0] nk0   = ak & ~(32'd1 << f);
    wire        crown = ak[f] | pr;
    wire [31:0] nm    = crown ? nm0 : (nm0 | (32'd1 << t));
    wire [31:0] nk    = crown ? (nk0 | (32'd1 << t)) : nk0;
    wire [31:0] rm    = jp ? (bm & ~(32'd1 << md)) : bm;
    wire [31:0] rk    = jp ? (bk & ~(32'd1 << md)) : bk;

    assign res = {nm, nk, rm, rk};

endmodule
