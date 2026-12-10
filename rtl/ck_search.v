// Monte Carlo search and board state of the draughts engine (side 0).
//
// Board: mm/mk = our men/kings, om/ok = rival men/kings (real board); wmm..wok = the
// rollout board. A turn is a sequence of sub-moves. For each legal sub-move, 20
// rollouts of 7 plies are played. Each ply draws a random legal move, captures
// first when any capture exists. The candidate scores our captures minus the rival's.
// See ck_engine.v for the protocol.
module ck_search #(
    parameter [15:0] SEED       = 16'hACE1,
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
    output reg        out_valid,
    output reg [4:0]  out_from,
    output reg [4:0]  out_to,
    output reg [4:0]  out_mid,
    output reg        out_jump,
    output reg        out_end,
    output reg        my_turn,
    output reg        game_over,
    output reg        won,
    output reg        draw
);
`include "ck_tables.vh"

localparam [3:0] S_IDLE     = 4'd0,
                 S_PA       = 4'd1,   // real board: any capture?
                 S_ROOT     = 4'd2,   // real board: walk the legal sub-moves
                 S_ROOT_END = 4'd3,   // root walk finished
                 S_MC_START = 4'd4,   // one candidate
                 S_RO_START = 4'd5,   // start a rollout from the candidate
                 S_RO_PA    = 4'd6,   // rollout board: any capture?
                 S_RO_SAMP  = 4'd7,   // rollout board: draw a random legal move
                 S_RO_APPLY = 4'd8,   // play it
                 S_RO_NEXT  = 4'd9,   // next rollout (or candidate done)
                 S_MC_DONE  = 4'd10,  // compare candidate with best
                 S_EMIT     = 4'd11;  // emit the best candidate

// ---- board state -----------------------------------------------------------
reg [31:0] mm, mk, om, ok;
reg [31:0] wmm, wmk, wom, wok;

reg [3:0]  st;
reg [6:0]  rk;                 // root scan index (sq*4+d)
reg [6:0]  pk;                 // rollout scan index
reg [6:0]  pst;                // random start of the rollout draw
reg        cont;               // this turn is in a capture chain
reg [4:0]  cont_sq;
reg        anyj, anyw;         // capture exists (real / rollout board)
reg        bst_valid;
reg        stuck;              // no legal move at our turn
reg [4:0]  cur_from, cur_to, cur_mid;
reg        cur_jump;
reg        best_valid;
reg [4:0]  best_from, best_to, best_mid;
reg        best_jump;
reg signed [7:0] cand_total;
reg signed [7:0] best_total;
reg [4:0]  r_idx;              // rollout 0..19
reg [2:0]  ply;                // ply 0..6
reg        ws;                 // side to move in the rollout (1 = rival)
reg [4:0]  bst_from, bst_to, bst_mid;
reg        bst_jump;
reg [8:0]  total;              // sub-moves played, both sides

wire [15:0] lfsr;
ck_lfsr #(.SEED(SEED)) u_lfsr (.clk(clk), .rst_n(rst_n), .q(lfsr));

// ---- candidate evaluators -----------------------------------------------------
// Pipelined scans: an index is presented on one clock, its candidate is registered
// (evrq / evwq) and the decision is taken on the next clock.
reg        pdone_r, pdone_w;   // the scan has presented its last index
reg [7:0]  resume_r;           // root scan index to continue from after a candidate
reg [6:0]  rkq;                // root index of the registered candidate
reg [6:0]  ixwq;               // rollout index of the registered candidate
reg [11:0] evrq, evwq;         // registered candidates
reg        vqr, vqw, lastw;    // registered: valid, last index of the scan
wire pres_r = ((st == S_PA) || (st == S_ROOT)) && !pdone_r;
wire pres_w = ((st == S_RO_PA) || (st == S_RO_SAMP)) && !pdone_w;

wire [11:0] ev_r;              // real board: we move
ck_cand u_cand_r (.am(mm), .ak(mk), .bm(om), .bk(ok), .k(rk), .ms(1'b0), .ev(ev_r));

wire [31:0] own_m = ws ? wom : wmm;
wire [31:0] own_k = ws ? wok : wmk;
wire [31:0] oth_m = ws ? wmm : wom;
wire [31:0] oth_k = ws ? wmk : wok;
wire [6:0]  idx_w = (st == S_RO_SAMP) ? (pk + pst) : pk;
wire [11:0] ev_w;              // rollout board: mover is ws
ck_cand u_cand_w (.am(own_m), .ak(own_k), .bm(oth_m), .bk(oth_k), .k(idx_w), .ms(ws), .ev(ev_w));

// Root filter: in a chain only jumps of the same piece; otherwise captures when any
// exist, else quiet moves. Sample filter: same rule on the rollout board.
// Both are applied to the registered candidates.
wire root_ok_q = evrq[11] && (cont ? (evrq[10] && rkq[6:2] == cont_sq)
                                   : (anyj ? evrq[10] : !evrq[10]));
wire samp_ok_q = evwq[11] && (anyw ? evwq[10] : !evwq[10]);

wire win_eng  = (om | ok) == 32'd0;   // rival has no pieces
wire lose_eng = (mm | mk) == 32'd0;   // we have no pieces

// ---- move application ----------------------------------------------------------
wire emitting = (st == S_EMIT);
wire [127:0] rR;               // real board, our move (root candidate or best)
ck_apply u_apply_r (
    .am(mm), .ak(mk), .bm(om), .bk(ok), .ms(1'b0),
    .f(emitting ? best_from : cur_from), .t(emitting ? best_to : cur_to),
    .md(emitting ? best_mid : cur_mid), .jp(emitting ? best_jump : cur_jump),
    .res(rR));

wire [127:0] rO;               // real board, rival move
ck_apply u_apply_o (
    .am(om), .ak(ok), .bm(mm), .bk(mk), .ms(1'b1),
    .f(opp_from), .t(opp_to), .md(opp_mid), .jp(opp_jump), .res(rO));

wire [127:0] rW;               // rollout board, the mover is ws
ck_apply u_apply_w (
    .am(own_m), .ak(own_k), .bm(oth_m), .bk(oth_k), .ms(ws),
    .f(bst_from), .t(bst_to), .md(bst_mid), .jp(bst_jump), .res(rW));

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        mm <= START0;   om <= START1;
        mk <= 32'd0;    ok <= 32'd0;
        wmm <= START0;  wom <= START1;
        wmk <= 32'd0;   wok <= 32'd0;
        st <= S_IDLE;
        rk <= 7'd0;     pk <= 7'd0;     pst <= 7'd0;
        pdone_r <= 1'b0; pdone_w <= 1'b0; resume_r <= 8'd0;
        rkq <= 7'd0; ixwq <= 7'd0; evrq <= 12'd0; evwq <= 12'd0;
        vqr <= 1'b0; vqw <= 1'b0; lastw <= 1'b0;
        cont <= 1'b0;   cont_sq <= 5'd0;
        anyj <= 1'b0;   anyw <= 1'b0;
        bst_valid <= 1'b0;
        stuck <= 1'b0;
        cur_from <= 5'd0; cur_to <= 5'd0; cur_mid <= 5'd0; cur_jump <= 1'b0;
        best_valid <= 1'b0;
        best_from <= 5'd0; best_to <= 5'd0; best_mid <= 5'd0; best_jump <= 1'b0;
        cand_total <= 8'sd0; best_total <= 8'sd0;
        r_idx <= 5'd0; ply <= 3'd0; ws <= 1'b0;
        bst_from <= 5'd0; bst_to <= 5'd0; bst_mid <= 5'd0; bst_jump <= 1'b0;
        total <= 9'd0;
        out_valid <= 1'b0; out_from <= 5'd0; out_to <= 5'd0; out_mid <= 5'd0;
        out_jump <= 1'b0; out_end <= 1'b0;
        my_turn <= (START_TURN != 0);
        game_over <= 1'b0; won <= 1'b0; draw <= 1'b0;
    end else begin
        out_valid <= 1'b0;
        out_end   <= 1'b0;
        game_over <= win_eng | lose_eng | stuck | (total >= 9'd400);
        won       <= win_eng & ~lose_eng & ~stuck;
        draw      <= ~win_eng & ~lose_eng & ~stuck & (total >= 9'd400);

        // Rival sub-move.
        if (opp_valid) begin
            om <= rO[127:96];
            ok <= rO[95:64];
            mm <= rO[63:32];
            mk <= rO[31:0];
            total <= total + 9'd1;
        end
        if (opp_end) my_turn <= 1'b1;

        // Register the candidates of the indices presented this clock.
        rkq   <= rk;
        evrq  <= ev_r;
        vqr   <= pres_r;
        ixwq  <= idx_w;
        evwq  <= ev_w;
        vqw   <= pres_w;
        lastw <= pres_w && (pk == 7'd127);

        // Present the next index of the scans.
        if (pres_r) begin
            if (rk == 7'd127) pdone_r <= 1'b1;
            else              rk <= rk + 7'd1;
        end
        if (pres_w) begin
            if (pk == 7'd127) pdone_w <= 1'b1;
            else              pk <= pk + 7'd1;
        end

        case (st)
            S_IDLE: begin
                if (my_turn && !game_over) begin
                    rk         <= 7'd0;
                    pdone_r    <= 1'b0;
                    anyj       <= 1'b0;
                    best_valid <= 1'b0;
                    st         <= cont ? S_ROOT : S_PA;
                end
            end

            // Any capture on the real board?
            S_PA: begin
                if (vqr && evrq[11] && evrq[10]) anyj <= 1'b1;
                if (vqr && rkq == 7'd127) begin
                    rk     <= 7'd0;
                    pdone_r <= 1'b0;
                    st     <= S_ROOT;
                end
            end

            S_ROOT: begin
                if (vqr && root_ok_q) begin
                    cur_from <= rkq[6:2];
                    cur_to   <= evrq[9:5];
                    cur_mid  <= evrq[4:0];
                    cur_jump <= evrq[10];
                    resume_r <= {1'b0, rkq} + 8'd1;   // continue after this square
                    st       <= S_MC_START;
                end else if (vqr && rkq == 7'd127) begin
                    st <= S_ROOT_END;
                end
            end

            S_ROOT_END: st <= S_EMIT;

            S_MC_START: begin
                cand_total <= cur_jump ? 8'sd20 : 8'sd0;
                r_idx      <= 5'd0;
                st         <= S_RO_START;
            end

            // Rollout board = real board with the candidate played.
            S_RO_START: begin
                wmm   <= rR[127:96];
                wmk   <= rR[95:64];
                wom   <= rR[63:32];
                wok   <= rR[31:0];
                ws    <= 1'b1;          // the rival replies first
                ply   <= 3'd0;
                anyw  <= 1'b0;
                pk    <= 7'd0;
                pdone_w <= 1'b0;
                st    <= S_RO_PA;
            end

            S_RO_PA: begin
                bst_valid <= 1'b0;
                if (vqw && evwq[11] && evwq[10]) anyw <= 1'b1;
                if (vqw && ixwq == 7'd127) begin
                    pk  <= 7'd0;
                    pdone_w <= 1'b0;
                    pst <= lfsr[6:0];
                    st  <= S_RO_SAMP;
                end
            end

            // Draw one legal move from a random start (wraps around the 128 indices).
            S_RO_SAMP: begin
                if (vqw && samp_ok_q) begin
                    bst_valid <= 1'b1;
                    bst_from  <= ixwq[6:2];
                    bst_to    <= evwq[9:5];
                    bst_mid   <= evwq[4:0];
                    bst_jump  <= evwq[10];
                    st        <= S_RO_APPLY;
                end else if (vqw && lastw) begin
                    st <= S_RO_NEXT;          // no legal move: rollout ends
                end
            end

            S_RO_APPLY: begin
                if (!ws) begin
                    wmm <= rW[127:96];
                    wmk <= rW[95:64];
                    wom <= rW[63:32];
                    wok <= rW[31:0];
                    if (bst_jump) cand_total <= cand_total + 8'sd1;
                end else begin
                    wom <= rW[127:96];
                    wok <= rW[95:64];
                    wmm <= rW[63:32];
                    wmk <= rW[31:0];
                    if (bst_jump) cand_total <= cand_total - 8'sd1;
                end
                if (ply == 3'd6) begin
                    st <= S_RO_NEXT;
                end else begin
                    ply  <= ply + 3'd1;
                    ws   <= ~ws;
                    anyw <= 1'b0;
                    pk   <= 7'd0;
                    pdone_w <= 1'b0;
                    st   <= S_RO_PA;
                end
            end

            S_RO_NEXT: begin
                if (r_idx == 5'd19) begin
                    st <= S_MC_DONE;
                end else begin
                    r_idx <= r_idx + 5'd1;
                    st    <= S_RO_START;
                end
            end

            S_MC_DONE: begin
                if (!best_valid || cand_total > best_total) begin
                    best_valid <= 1'b1;
                    best_total <= cand_total;
                    best_from  <= cur_from;
                    best_to    <= cur_to;
                    best_mid   <= cur_mid;
                    best_jump  <= cur_jump;
                end
                if (resume_r == 8'd128) begin
                    st <= S_ROOT_END;
                end else begin
                    rk      <= resume_r[6:0];
                    pdone_r <= 1'b0;
                    st      <= S_ROOT;
                end
            end

            S_EMIT: begin
                st <= S_IDLE;
                if (best_valid) begin
                    mm <= rR[127:96];
                    mk <= rR[95:64];
                    om <= rR[63:32];
                    ok <= rR[31:0];
                    out_valid <= 1'b1;
                    out_from  <= best_from;
                    out_to    <= best_to;
                    out_mid   <= best_mid;
                    out_jump  <= best_jump;
                    total     <= total + 9'd1;
                    // A capture that does not crown continues the turn with the same piece.
                    if (best_jump && !(PROM0[best_to] && !mk[best_from])) begin
                        out_end <= 1'b0;
                        cont    <= 1'b1;
                        cont_sq <= best_to;
                    end else begin
                        out_end <= 1'b1;
                        cont    <= 1'b0;
                        my_turn <= 1'b0;
                    end
                end else if (cont) begin
                    // Chain finished: end the turn with no move.
                    out_end <= 1'b1;
                    cont    <= 1'b0;
                    my_turn <= 1'b0;
                end else begin
                    // No legal move at all: we lose.
                    out_end <= 1'b1;
                    stuck   <= 1'b1;
                    my_turn <= 1'b0;
                end
            end

            default: st <= S_IDLE;
        endcase
    end
end

endmodule
