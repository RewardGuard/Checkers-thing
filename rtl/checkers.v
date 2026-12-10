// Checkers (English draughts) with a VGA board and a Monte Carlo AI.
//
// Top level. Single clock: clk_sys runs everything; the VGA pixel rate is clk_sys/2
// (pix_en). Buttons move the cursor and select. Human rules: men move up, captures are
// mandatory, a capture chain must be finished, a man on row 0 becomes a king.
// The AI (ia_minimax, wrapping ck_engine) plays when it is its turn.
//
// Module hierarchy:
//   checkers
//    +-- vga_controller    (640x480 timing)
//    +-- checkers_vga      (board pixels)
//    +-- ck_capture        (captures on the current board: any_h)
//    +-- ck_capture        (captures on the board after the human's move: cont_from)
//    +-- ck_move_check     (is the human's sub-move legal)
//    +-- ia_minimax        (AI adapter)
//         +-- ck_engine    (protocol + controller)
//              +-- ck_search (state machine, board, rollouts)
//                   +-- ck_lfsr, ck_cand (x2), ck_apply (x3)
module checkers (
    input  wire       clk_sys,
    input  wire       rst,
    input  wire       btn_up,
    input  wire       btn_down,
    input  wire       btn_left,
    input  wire       btn_right,
    input  wire       btn_select,
    output wire [3:0] vga_r,
    output wire [3:0] vga_g,
    output wire [3:0] vga_b,
    output wire       vga_hs,
    output wire       vga_vs
);
    // ---- input registers: every input reaches a flop first, so the input delay
    // never sits in front of the logic (the reset fans out to the whole board).
    reg rst_q1, rst_q;
    reg btn_up_q, btn_down_q, btn_left_q, btn_right_q, btn_select_q;
    always @(posedge clk_sys) begin
        rst_q1 <= rst;
        rst_q  <= rst_q1;
        btn_up_q     <= btn_up;
        btn_down_q   <= btn_down;
        btn_left_q   <= btn_left;
        btn_right_q  <= btn_right;
        btn_select_q <= btn_select;
    end

    // ---- board: 64 squares x 3 bits, index = row*8 + col -------------------
    // 0 empty, 1 human man, 2 human king, 3 AI man, 4 AI king
    reg [2:0] board [0:63];
    wire [191:0] board_flat;
    genvar g;
    generate
        for (g = 0; g < 64; g = g + 1) begin : flatten_board
            assign board_flat[(g*3) +: 3] = board[g];
        end
    endgenerate

    // ---- cursor, selection, turn --------------------------------------------
    reg [2:0] cursor_x;
    reg [2:0] cursor_y;
    wire [5:0] cur_idx = {cursor_y, cursor_x};
    reg       sel;                    // a piece is selected
    reg [5:0] orig;                   // its square
    reg       chain;                  // a capture chain is in progress
    reg [5:0] chain_sq;
    reg       turno;                  // 0 = human, 1 = AI
    reg       game_over;
    reg [9:0] moves_cnt;              // sub-moves played (draw at 400)

    // ---- edge detection on the buttons -----------------------------------
    reg up_d, down_d, left_d, right_d, sel_d;
    wire up_p    = btn_up_q     & ~up_d;
    wire down_p  = btn_down_q   & ~down_d;
    wire left_p  = btn_left_q   & ~left_d;
    wire right_p = btn_right_q  & ~right_d;
    wire sel_p   = btn_select_q & ~sel_d;

    // ---- pixel clock enable ------------------------------------------------
    reg pix_en;

    // ---- VGA ------------------------------------------------------------------
    wire [9:0] vga_x, vga_y;
    wire       video_on;
    vga_controller vga_inst (
        .clk(clk_sys), .rst(rst_q), .pix_en(pix_en),
        .x(vga_x), .y(vga_y), .hsync(vga_hs), .vsync(vga_vs), .video_on(video_on));

    checkers_vga render_inst (
        .vga_x(vga_x), .vga_y(vga_y), .video_on(video_on), .board_flat(board_flat),
        .cursor_x(cursor_x), .cursor_y(cursor_y),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b));

    // ---- captures and the human's move -----------------------------------
    wire       any_h;                 // human has a capture on the current board
    wire       cap_unused;
    ck_capture cap_now (.brd(board_flat), .sq(6'd0), .cap_from(cap_unused), .any_h(any_h));

    wire [191:0] next_board;          // board after the selected move (for the chain rule)
    wire [2:0]   pf = board[sel ? orig : cur_idx];
    wire         mc_legal, mc_jump, mc_crown;
    wire [5:0]   mc_mid;
    wire [5:0]   mv_from = chain ? chain_sq : orig;
    ck_move_check mc (
        .brd(board_flat), .from(mv_from), .to(cur_idx), .chain(chain), .any_h(any_h),
        .legal(mc_legal), .jump(mc_jump), .mid(mc_mid), .crown(mc_crown));

    genvar k;
    generate
        for (k = 0; k < 64; k = k + 1) begin : next_sq
            wire is_orig = sel && (orig == k);
            wire is_dest = (cur_idx == k);
            wire is_mid  = mc_jump && (mc_mid == k);
            wire [2:0] pass = is_orig ? 3'd0 : board[k];
            assign next_board[(k*3) +: 3] =
                is_mid ? 3'd0 :
                is_dest ? (mc_crown ? 3'd2 : board[sel ? orig : cur_idx]) :
                pass;
        end
    endgenerate

    wire cap_next_unused;
    wire cont_from_dest;              // the moved piece can capture again from the destination
    ck_capture cap_next (.brd(next_board), .sq(cur_idx), .cap_from(cont_from_dest), .any_h());

    // ---- AI -------------------------------------------------------------------
    reg         hv;
    reg [5:0]   hfrom, hto, hmid;
    reg         hjump, hend;
    wire        ia_valid, ia_jump, ia_end, ia_over, ia_won, ia_draw;
    wire [5:0]  ia_from, ia_to, ia_mid;
    ia_minimax mi_ia (
        .clk(clk_sys), .rst(rst_q),
        .hv(hv), .hfrom(hfrom), .hto(hto), .hmid(hmid), .hjump(hjump), .hend(hend),
        .ia_valid(ia_valid), .ia_from(ia_from), .ia_to(ia_to), .ia_mid(ia_mid),
        .ia_jump(ia_jump), .ia_end(ia_end), .ia_over(ia_over), .ia_won(ia_won),
        .ia_draw(ia_draw));

    integer i;
    always @(posedge clk_sys) begin
        if (rst_q) begin
            pix_en <= 1'b0;
        end else begin
            pix_en <= ~pix_en;
        end
    end

    always @(posedge clk_sys) begin
        if (rst_q) begin
            cursor_x  <= 3'd0;
            cursor_y  <= 3'd7;
            sel       <= 1'b0;
            orig      <= 6'd0;
            chain     <= 1'b0;
            chain_sq  <= 6'd0;
            turno     <= 1'b0;             // human starts
            game_over <= 1'b0;
            moves_cnt <= 10'd0;
            hv <= 1'b0; hend <= 1'b0; hjump <= 1'b0;
            hfrom <= 6'd0; hto <= 6'd0; hmid <= 6'd0;
            up_d <= 1'b0; down_d <= 1'b0; left_d <= 1'b0; right_d <= 1'b0; sel_d <= 1'b0;
            for (i = 0; i < 64; i = i + 1) board[i] <= 3'd0;
            // Start position: AI men on rows 0-2, human men on rows 5-7, dark squares only.
            for (i = 0; i < 64; i = i + 1) begin
                if ((i / 8 + i % 8) % 2 == 1) begin
                    if (i / 8 < 3)       board[i] <= 3'd3;
                    else if (i / 8 > 4)  board[i] <= 3'd1;
                end
            end
        end else begin
            up_d <= btn_up_q; down_d <= btn_down_q; left_d <= btn_left_q; right_d <= btn_right_q;
            sel_d <= btn_select_q;
            hv   <= 1'b0;
            hend <= 1'b0;

            if (up_p    && cursor_y > 3'd0) cursor_y <= cursor_y - 3'd1;
            if (down_p  && cursor_y < 3'd7) cursor_y <= cursor_y + 3'd1;
            if (left_p  && cursor_x > 3'd0) cursor_x <= cursor_x - 3'd1;
            if (right_p && cursor_x < 3'd7) cursor_x <= cursor_x + 3'd1;

            // Human's turn.
            if (!turno && !game_over && sel_p) begin
                if (!sel) begin
                    if ((pf == 3'd1 || pf == 3'd2) && (!chain || cur_idx == chain_sq)) begin
                        orig <= cur_idx;
                        sel  <= 1'b1;
                    end
                end else if (mc_legal) begin
                    board[cur_idx] <= mc_crown ? 3'd2 : board[orig];
                    board[orig]    <= 3'd0;
                    if (mc_jump) board[mc_mid] <= 3'd0;
                    hv    <= 1'b1;
                    hfrom <= orig;
                    hto   <= cur_idx;
                    hmid  <= mc_mid;
                    hjump <= mc_jump;
                    moves_cnt <= moves_cnt + 10'd1;
                    if (mc_jump && !mc_crown && cont_from_dest) begin
                        chain    <= 1'b1;
                        chain_sq <= cur_idx;
                        orig     <= cur_idx;
                        sel      <= 1'b1;
                        hend     <= 1'b0;
                    end else begin
                        chain    <= 1'b0;
                        sel      <= 1'b0;
                        turno    <= 1'b1;
                        hend     <= 1'b1;
                    end
                end else if (!chain) begin
                    sel <= 1'b0;
                end
            end

            // AI's sub-moves: apply them to the board as they come from the engine.
            if (turno && ia_valid) begin
                board[ia_to] <= (ia_to[5:3] == 3'd7 && board[ia_from] == 3'd3) ? 3'd4 : board[ia_from];
                board[ia_from] <= 3'd0;
                if (ia_jump) board[ia_mid] <= 3'd0;
                moves_cnt <= moves_cnt + 10'd1;
            end
            if (turno && ia_end) begin
                turno <= 1'b0;
            end

            if (ia_over || ia_draw) game_over <= 1'b1;
        end
    end

endmodule
