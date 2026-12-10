// Is a human sub-move legal? Checks the piece, the empty dark landing, the direction
// (men move up only), a single step or a jump over an AI piece, mandatory capture
// (a step is illegal while any capture exists), and the chain rule (inside a chain
// the caller only passes the chain's piece, and only a jump is legal).
// crown: the human man lands on row 0 and becomes a king (its turn then ends).
module ck_move_check (
    input  wire [191:0] brd,
    input  wire [5:0]   from,
    input  wire [5:0]   to,
    input  wire         chain,
    input  wire         any_h,
    output reg          legal,
    output reg          jump,
    output reg  [5:0]   mid,
    output reg          crown
);
    integer fr, fc, tr, tc, dr, dc, adx, mi;
    reg [2:0] pf, pt, pm;
    reg       ok_piece, dark_to, geom, base_ok;
    always @* begin
        legal = 1'b0;
        jump  = 1'b0;
        mid   = 6'd0;
        crown = 1'b0;
        fr = from[5:3];  fc = from[2:0];
        tr = to[5:3];    tc = to[2:0];
        dr = tr - fr;    dc = tc - fc;
        adx = (dr < 0) ? -dr : dr;
        pf = brd[(from * 3) +: 3];
        pt = brd[(to * 3) +: 3];
        ok_piece = (pf == 3'd1) || (pf == 3'd2);
        dark_to  = ((tr + tc) % 2) == 1;
        geom     = (dr * dr == dc * dc) && (adx == 1 || adx == 2);
        base_ok  = ok_piece && (pt == 3'd0) && dark_to && geom && (pf == 3'd2 || dr < 0);
        mi  = ((fr + tr) >> 1) * 8 + ((fc + tc) >> 1);
        pm  = brd[(mi * 3) +: 3];
        mid = mi[5:0];
        if (adx == 1) begin
            legal = base_ok && !chain && !any_h;
        end else if (adx == 2) begin
            legal = base_ok && (pm == 3'd3 || pm == 3'd4);
            jump  = legal;
            crown = legal && (pf == 3'd1) && (tr == 0);
        end
    end
endmodule
