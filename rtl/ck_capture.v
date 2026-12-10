// Capture rules on the 64-square board (3 bits per square).
// Codes: 0 empty, 1 human man, 2 human king, 3 AI man, 4 AI king.
// Human men move up (row decreases), AI men move down; kings move both ways.
//   cap_from : the piece on sq (if human) has a capture from sq
//   any_h    : the human has a capture somewhere (captures are mandatory)
module ck_capture (
    input  wire [191:0] brd,
    input  wire [5:0]   sq,
    output reg          cap_from,
    output reg          any_h
);
    integer i, d;

    function jump_dir;             // capture from s in direction dd (0..3), piece owner human?
        input [191:0] b;
        input [5:0]   s;
        input [1:0]   dd;
        input         human;
        input         king;
        integer r, c, dr, dc, mr, mc, lr, lc, li, mi;
        reg [2:0] mid_p, land_p;
        begin
            r  = s[5:3];
            c  = s[2:0];
            dr = dd[1] ? 1 : -1;
            dc = dd[0] ? 1 : -1;
            mr = r + dr;
            mc = c + dc;
            lr = r + 2 * dr;
            lc = c + 2 * dc;
            jump_dir = 1'b0;
            if (king || (human ? (dr < 0) : (dr > 0))) begin
                if (mr >= 0 && mr < 8 && mc >= 0 && mc < 8 && lr >= 0 && lr < 8 && lc >= 0 && lc < 8) begin
                    mi = mr * 8 + mc;
                    li = lr * 8 + lc;
                    mid_p  = b[(mi * 3) +: 3];
                    land_p = b[(li * 3) +: 3];
                    if (human ? (mid_p == 3'd3 || mid_p == 3'd4) : (mid_p == 3'd1 || mid_p == 3'd2))
                        if (land_p == 3'd0) jump_dir = 1'b1;
                end
            end
        end
    endfunction

    always @* begin
        cap_from = 1'b0;
        any_h    = 1'b0;
        for (d = 0; d < 4; d = d + 1) begin
            if (brd[(sq * 3) +: 3] == 3'd1 || brd[(sq * 3) +: 3] == 3'd2)
                if (jump_dir(brd, sq, d[1:0], 1'b1, brd[(sq * 3) +: 3] == 3'd2))
                    cap_from = 1'b1;
        end
        for (i = 0; i < 64; i = i + 1) begin
            if (brd[(i * 3) +: 3] == 3'd1 || brd[(i * 3) +: 3] == 3'd2)
                for (d = 0; d < 4; d = d + 1)
                    if (jump_dir(brd, i[5:0], d[1:0], 1'b1, brd[(i * 3) +: 3] == 3'd2))
                        any_h = 1'b1;
        end
    end
endmodule
