// English draughts (8x8) engine. Side 0 (this engine) starts and moves toward row 0.
//
// Rules: 12 men per side on dark squares. Men move diagonally forward, kings in all
// four directions. Capturing is mandatory: if any capture exists, a capture must be
// played. A capture may be followed by another capture of the same piece in the
// same turn (the engine decides each sub-move). A man that reaches the back row is
// crowned and its turn ends. Win: the other side has no pieces. Loss: no pieces or
// no legal move. Draw: 400 sub-moves.
//
// Choice (Monte Carlo): for each legal sub-move of this turn, play 20 random rollouts
// of 7 plies. Rollouts alternate sides, starting with the rival. In each ply a random
// legal move is drawn (captures are mandatory, so only captures when any exist). The
// score of a candidate = our captures minus the rival's captures over the rollouts,
// plus 1 per rollout for a capture by the candidate itself. The best candidate wins.
//
// Protocol per clock: out_valid=1 -> a sub-move (out_from -> out_to, out_mid if jump)
// was made; out_end=1 -> this turn is over (may come with out_valid, or alone).
module ck_engine #(
    parameter [15:0] SEED = 16'hACE1   // LFSR seed, must be nonzero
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

// One candidate evaluation: {valid, jump, to[4:0], mid[4:0]}  (12 bits).
// am/ak: mover's men/kings, bm/bk: other side. k = sq*4 + d. ms: mover is side 1.
function [11:0] evc;
    input [31:0] am, ak, bm, bk;
    input [6:0]  k;
    input        ms;
    reg   [4:0]  sq;
    reg   [1:0]  d;
    reg   [5:0]  t1, t2;
    reg   [31:0] occ;
    reg          mine, dok, vs, vj;
    begin
        sq   = k[6:2];
        d    = k[1:0];
        t1   = stp(k);
        t2   = jmp(k);
        occ  = am | ak | bm | bk;
        mine = am[sq] | ak[sq];
        // men move forward only: side 0 uses d = 0,1 (rows decreasing), side 1 d = 2,3
        dok  = ak[sq] | (ms ? d[1] : ~d[1]);
        vs   = dok && (t1 != 6'd63) && !occ[t1[4:0]];
        vj   = dok && (t1 != 6'd63) && (t2 != 6'd63) && (bm[t1[4:0]] | bk[t1[4:0]]) && !occ[t2[4:0]];
        evc  = {mine && (vs || vj), vj, (vj ? t2[4:0] : t1[4:0]), t1[4:0]};
    end
endfunction

// Play one sub-move. a = mover (men am, kings ak), b = other side (bm, bk).
// Returns {am', ak', bm', bk'}. The mover is crowned on its last row.
function [127:0] app;
    input [31:0] am, ak, bm, bk;
    input        ms;
    input [4:0]  f, t, md;
    input        jp;
    reg   [31:0] nm, nk, rm, rk2;
    reg          pr;
    begin
        pr  = ms ? PROM1[t] : PROM0[t];
        nm  = am & ~(32'd1 << f);
        nk  = ak & ~(32'd1 << f);
        if (ak[f] || pr) nk = nk | (32'd1 << t);
        else             nm = nm | (32'd1 << t);
        rm  = bm;
        rk2 = bk;
        if (jp) begin
            rm  = rm  & ~(32'd1 << md);
            rk2 = rk2 & ~(32'd1 << md);
        end
        app = {nm, nk, rm, rk2};
    end
endfunction

reg [127:0] r;                 // result of app()
// Real board (ours = side 0).
reg [31:0] mm, mk, om, ok;
// Rollout board.
reg [31:0] wmm, wmk, wom, wok;

reg [3:0]  st;
reg [6:0]  rk;                 // root scan index (sq*4+d)
reg [6:0]  pk;                 // rollout scan index
reg [6:0]  pst;                // random start for the rollout sample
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
reg [15:0] lfsr;

// Real-board evaluator (we move).
wire [11:0] ev_r = evc(mm, mk, om, ok, rk, 1'b0);

// Rollout-board evaluator. Index = sample start + pk while sampling, else pk.
wire [6:0]  idx_w = (st == S_RO_SAMP) ? (pk + pst) : pk;
wire [31:0] own_m = ws ? wom : wmm;
wire [31:0] own_k = ws ? wok : wmk;
wire [31:0] oth_m = ws ? wmm : wom;
wire [31:0] oth_k = ws ? wmk : wok;
wire [11:0] ev_w  = evc(own_m, own_k, oth_m, oth_k, idx_w, ws);

// Root candidate filter: in a chain only jumps of the same piece; otherwise captures
// when any exist, else quiet moves.
wire        root_ok = ev_r[11] && (cont ? (ev_r[10] && rk[6:2] == cont_sq)
                                        : (anyj ? ev_r[10] : !ev_r[10]));
// Rollout sample filter, same rule on the rollout board.
wire        samp_ok = ev_w[11] && (anyw ? ev_w[10] : !ev_w[10]);

wire win_eng  = (om | ok) == 32'd0;   // rival has no pieces
wire lose_eng = (mm | mk) == 32'd0;   // we have no pieces

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        mm <= START0;   om <= START1;
        mk <= 32'd0;    ok <= 32'd0;
        wmm <= START0;  wom <= START1;
        wmk <= 32'd0;   wok <= 32'd0;
        st <= S_IDLE;
        rk <= 7'd0;     pk <= 7'd0;     pst <= 7'd0;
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
        lfsr <= SEED;
        out_valid <= 1'b0; out_from <= 5'd0; out_to <= 5'd0; out_mid <= 5'd0;
        out_jump <= 1'b0; out_end <= 1'b0;
        my_turn <= 1'b1;
        game_over <= 1'b0; won <= 1'b0; draw <= 1'b0;
    end else begin
        lfsr      <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
        out_valid <= 1'b0;
        out_end   <= 1'b0;
        game_over <= win_eng | lose_eng | stuck | (total >= 9'd400);
        won       <= win_eng & ~lose_eng & ~stuck;
        draw      <= ~win_eng & ~lose_eng & ~stuck & (total >= 9'd400);

        // Rival sub-move (human).
        if (opp_valid) begin
            r = app(om, ok, mm, mk, 1'b1, opp_from, opp_to, opp_mid, opp_jump);
            om <= r[127:96];
            ok <= r[95:64];
            mm <= r[63:32];
            mk <= r[31:0];
            total <= total + 9'd1;
        end
        if (opp_end) begin
            my_turn <= 1'b1;
        end

        case (st)
            S_IDLE: begin
                if (my_turn && !game_over) begin
                    rk        <= 7'd0;
                    anyj      <= 1'b0;
                    best_valid <= 1'b0;
                    st        <= cont ? S_ROOT : S_PA;
                end
            end

            // Any capture on the real board?
            S_PA: begin
                if (ev_r[11] && ev_r[10]) anyj <= 1'b1;
                if (rk == 7'd127) begin
                    rk <= 7'd0;
                    st <= S_ROOT;
                end else begin
                    rk <= rk + 7'd1;
                end
            end

            S_ROOT: begin
                if (root_ok) begin
                    cur_from <= rk[6:2];
                    cur_to   <= ev_r[9:5];
                    cur_mid  <= ev_r[4:0];
                    cur_jump <= ev_r[10];
                    st       <= S_MC_START;
                end else if (rk == 7'd127) begin
                    st <= S_ROOT_END;
                end else begin
                    rk <= rk + 7'd1;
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
                r = app(mm, mk, om, ok, 1'b0, cur_from, cur_to, cur_mid, cur_jump);
                wmm <= r[127:96];
                wmk <= r[95:64];
                wom <= r[63:32];
                wok <= r[31:0];
                ws    <= 1'b1;          // the rival replies first
                ply   <= 3'd0;
                anyw  <= 1'b0;
                pk    <= 7'd0;
                st    <= S_RO_PA;
            end

            S_RO_PA: begin
                bst_valid <= 1'b0;
                if (ev_w[11] && ev_w[10]) anyw <= 1'b1;
                if (pk == 7'd127) begin
                    pk  <= 7'd0;
                    pst <= lfsr[6:0];
                    st  <= S_RO_SAMP;
                end else begin
                    pk <= pk + 7'd1;
                end
            end

            // Draw one legal move from a random start (wraps around the 128 indices).
            S_RO_SAMP: begin
                if (samp_ok) begin
                    bst_valid <= 1'b1;
                    bst_from  <= idx_w[6:2];
                    bst_to    <= ev_w[9:5];
                    bst_mid   <= ev_w[4:0];
                    bst_jump  <= ev_w[10];
                    st        <= S_RO_APPLY;
                end else if (pk == 7'd127) begin
                    st <= S_RO_NEXT;          // no legal move: rollout ends
                end else begin
                    pk <= pk + 7'd1;
                end
            end

            S_RO_APPLY: begin
                if (!ws) begin
                    r = app(wmm, wmk, wom, wok, 1'b0, bst_from, bst_to, bst_mid, bst_jump);
                    wmm <= r[127:96];
                    wmk <= r[95:64];
                    wom <= r[63:32];
                    wok <= r[31:0];
                    if (bst_jump) cand_total <= cand_total + 8'sd1;
                end else begin
                    r = app(wom, wok, wmm, wmk, 1'b1, bst_from, bst_to, bst_mid, bst_jump);
                    wom <= r[127:96];
                    wok <= r[95:64];
                    wmm <= r[63:32];
                    wmk <= r[31:0];
                    if (bst_jump) cand_total <= cand_total - 8'sd1;
                end
                if (ply == 3'd6) begin
                    st <= S_RO_NEXT;
                end else begin
                    ply  <= ply + 3'd1;
                    ws   <= ~ws;
                    anyw <= 1'b0;
                    pk   <= 7'd0;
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
                if (rk == 7'd127) begin
                    st <= S_ROOT_END;
                end else begin
                    rk <= rk + 7'd1;
                    st <= S_ROOT;
                end
            end

            S_EMIT: begin
                st <= S_IDLE;
                if (best_valid) begin
                    r = app(mm, mk, om, ok, 1'b0, best_from, best_to, best_mid, best_jump);
                    mm <= r[127:96];
                    mk <= r[95:64];
                    om <= r[63:32];
                    ok <= r[31:0];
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
