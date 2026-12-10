module checkers (
    input wire clk_sys,          
    input wire rst,            
   
    // Buttons
    input wire btn_up,
    input wire btn_down,
    input wire btn_left,
    input wire btn_right,
    input wire btn_select,
    input wire btn_reset,     
    
    // VGA outputs
    output reg [3:0] vga_r,
    output reg [3:0] vga_g,
    output reg [3:0] vga_b,
    output wire      vga_hs,
    output wire      vga_vs
);

    // Physical reset, for button
    wire reset_juego = rst || btn_reset;

    // VGA clock (50MHz a 25MHz)
    reg clk_25mhz = 0;
    always @(posedge clk_sys or posedge rst) begin
        if (rst) clk_25mhz <= 0;
        else     clk_25mhz <= ~clk_25mhz;
    end

    // Board representation 8x8 (64 squares)
    // 3'b000 = Blank, 3'b001 = Player, 3'b010 = Human's king, 3'b011 = AI, 3'b100 = AI's king
    reg [2:0] board [0:63];

    reg [2:0] cursor_x; // 0-7
    reg [2:0] cursor_y; // 0-7
    wire [5:0] cursor_index = {cursor_y, cursor_x};

    reg seleccionado = 0;
    reg [5:0] origen_sel;

    // Function to convert from 64 squares ==> 32 squares
    // This environment takes on account the 64 squares of a board
    // The engine nly the 32 where the game is played
    function [4:0] grid_to_dark_idx;
        input [2:0] r;
        input [2:0] c;
        begin
            grid_to_dark_idx = 5'd31 - ((r << 2) + (c >> 1)); // tablero girado 180 grados respecto al motor
        end
    endfunction

    function [5:0] dark_idx_to_grid;
        input [4:0] idx;
        reg [2:0] r, c;
        reg [4:0] i2;
        begin
            i2 = 5'd31 - idx;   // tablero girado 180 grados respecto al motor
            r = i2[4:2];
            c = (r[0] == 1'b0) ? ((i2[1:0] << 1) + 1) : (i2[1:0] << 1);
            dark_idx_to_grid = {r, c};
        end
    endfunction

    // Communication with ck_engine
    reg         human_opp_valid;
    reg  [4:0]  human_opp_from;
    reg  [4:0]  human_opp_to;
    reg         human_opp_jump;
    reg  [4:0]  human_opp_mid;
    reg         human_opp_end;

    wire        ai_out_valid;
    wire [4:0]  ai_out_from;
    wire [4:0]  ai_out_to;
    wire [4:0]  ai_out_mid;
    wire        ai_out_jump;
    wire        ai_out_end;
    wire        ai_my_turn;
    wire        ai_game_over;
    wire        ai_won;
    wire        ai_draw;

    // Instance of ck_engine
    ck_engine #(
        .SEED(16'hACE1)
    ) mi_motor_ia (
        .clk(clk_25mhz),
        .rst_n(!reset_juego), // ck_engine usa rst_n activo en bajo
        .opp_valid(human_opp_valid),
        .opp_from(human_opp_from),
        .opp_to(human_opp_to),
        .opp_jump(human_opp_jump),
        .opp_mid(human_opp_mid),
        .opp_end(human_opp_end),
        .out_valid(ai_out_valid),
        .out_from(ai_out_from),
        .out_to(ai_out_to),
        .out_mid(ai_out_mid),
        .out_jump(ai_out_jump),
        .out_end(ai_out_end),
        .my_turn(ai_my_turn),
        .game_over(ai_game_over),
        .won(ai_won),
        .draw(ai_draw)
    );

    // Coordinates & signals for VGA
    wire [9:0] vga_x;
    wire [9:0] vga_y;
    wire       video_on;

    vga_controller vga_inst (
        .clk_25mhz (clk_25mhz),
        .rst       (rst),
        .x         (vga_x),
        .y         (vga_y),
        .hsync     (vga_hs),
        .vsync     (vga_vs),
        .video_on  (video_on)
    );

    wire [4:0] grid_x = vga_x[9:5]; 
    wire [4:0] grid_y = vga_y[9:5]; 
    wire [4:0] local_x = vga_x[4:0];
    wire [4:0] local_y = vga_y[4:0];
    
    wire in_board = (grid_x < 5'd8) && (grid_y < 5'd8);
    wire [5:0] board_index = {grid_y[2:0], grid_x[2:0]};

    wire is_dark = ((grid_x[2:0] + grid_y[2:0]) % 2 == 1);
    wire is_highlighted = (grid_x[2:0] == cursor_x && grid_y[2:0] == cursor_y);

    wire [4:0] dx = (local_x > 16) ? (local_x - 16) : (16 - local_x);
    wire [4:0] dy = (local_y > 16) ? (local_y - 16) : (16 - local_y);
    wire is_circle = (dx + dy < 12);

    // Combinational logic for player validation
    wire [2:0] orig_x = origen_sel[2:0];
    wire [2:0] orig_y = origen_sel[5:3];
    wire [2:0] dest_x = cursor_x;
    wire [2:0] dest_y = cursor_y;

    wire [2:0] delta_x = (orig_x > dest_x) ? (orig_x - dest_x) : (dest_x - orig_x);
    wire [2:0] delta_y = (orig_y > dest_y) ? (orig_y - dest_y) : (dest_y - orig_y);

    wire es_diagonal     = (delta_x == delta_y);
    wire es_paso_simple  = (delta_x == 3'd1);
    wire es_salto        = (delta_x == 3'd2);
    wire avanza_correcto = (board[origen_sel] == 3'b010) || (dest_y < orig_y);

    wire [2:0] mid_x     = (orig_x + dest_x) >> 1;
    wire [2:0] mid_y     = (orig_y + dest_y) >> 1;
    wire [5:0] mid_index = {mid_y, mid_x};

    // Conversions
    wire [5:0] ai_grid_from = dark_idx_to_grid(ai_out_from);
    wire [5:0] ai_grid_to   = dark_idx_to_grid(ai_out_to);
    wire [5:0] ai_grid_mid  = dark_idx_to_grid(ai_out_mid);

    // Counter for blinks once the game ends
    reg [5:0] blink_counter;
    always @(posedge vga_vs or posedge reset_juego) begin
        if (reset_juego)
            blink_counter <= 6'd0;
        else
            blink_counter <= blink_counter + 6'd1;
    end
    wire blink_state = blink_counter[5];

    // Sequential logic
    integer i, r, c;
    always @(posedge clk_25mhz or posedge reset_juego) begin
        if (reset_juego) begin
            cursor_x <= 3'd0;
            cursor_y <= 3'd7;
            seleccionado <= 1'b0;
            human_opp_valid <= 1'b0;
            human_opp_end   <= 1'b0;

            for (i = 0; i < 64; i = i + 1) board[i] <= 3'b000;

            // Initial Pieces
            for (r = 0; r < 8; r = r + 1) begin
                for (c = 0; c < 8; c = c + 1) begin
                    if ((r + c) % 2 == 1) begin
                        if (r < 3)      board[{r[2:0], c[2:0]}] <= 3'b011; // AI
                        else if (r > 4) board[{r[2:0], c[2:0]}] <= 3'b001; // Human
                    end
                end
            end

        end else begin
            // Default pulses (0)
            human_opp_valid <= 1'b0;
            human_opp_end   <= 1'b0;

            // If the game has not ended allow the usement of cursor
            if (!ai_game_over) begin
                // Cursor movement via buttons
                if (btn_up && cursor_y > 0)       cursor_y <= cursor_y - 1;
                if (btn_down && cursor_y < 7)     cursor_y <= cursor_y + 1;
                if (btn_left && cursor_x > 0)     cursor_x <= cursor_x - 1;
                if (btn_right && cursor_x < 7)    cursor_x <= cursor_x + 1;

                // Player's turn
                if (!ai_my_turn) begin
                    if (btn_select) begin
                        if (!seleccionado) begin
                            if (board[cursor_index] == 3'b001 || board[cursor_index] == 3'b010) begin
                                origen_sel   <= cursor_index;
                                seleccionado <= 1'b1;
                            end
                        end else begin
                            if ((board[cursor_index] == 3'b000) && es_diagonal && avanza_correcto) begin
                                
                                // Simple movement
                                if (es_paso_simple) begin
                                    board[cursor_index] <= (dest_y == 3'd0) ? 3'b010 : board[origen_sel];
                                    board[origen_sel]   <= 3'b000;
                                    seleccionado        <= 1'b0;

                                    human_opp_valid <= 1'b1;
                                    human_opp_from  <= grid_to_dark_idx(orig_y, orig_x);
                                    human_opp_to    <= grid_to_dark_idx(dest_y, dest_x);
                                    human_opp_jump  <= 1'b0;
                                    human_opp_mid   <= 5'd0;
                                    human_opp_end   <= 1'b1;
                                end
                                
                                // Jump Capture
                                else if (es_salto && (board[mid_index] == 3'b011 || board[mid_index] == 3'b100)) begin
                                    board[cursor_index] <= (dest_y == 3'd0) ? 3'b010 : board[origen_sel];
                                    board[origen_sel]   <= 3'b000;
                                    board[mid_index]    <= 3'b000;
                                    seleccionado        <= 1'b0;

                                    human_opp_valid <= 1'b1;
                                    human_opp_from  <= grid_to_dark_idx(orig_y, orig_x);
                                    human_opp_to    <= grid_to_dark_idx(dest_y, dest_x);
                                    human_opp_jump  <= 1'b1;
                                    human_opp_mid   <= grid_to_dark_idx(mid_y, mid_x);
                                    human_opp_end   <= 1'b1;
                                end else begin
                                    seleccionado <= 1'b0;
                                end

                            end else begin
                                seleccionado <= 1'b0;
                            end
                        end
                    end
                end

                // ck_engine.v turn
                if (ai_out_valid) begin
                    board[ai_grid_to]   <= (ai_grid_to[5:3] == 3'd7 && board[ai_grid_from] == 3'b011) ? 3'b100 : board[ai_grid_from];
                    board[ai_grid_from] <= 3'b000;

                    if (ai_out_jump) begin
                        board[ai_grid_mid] <= 3'b000;
                    end
                end
            end
        end
    end

    // VGA combinational block
    always @(*) begin
        if (!video_on) begin
            vga_r = 4'h0; vga_g = 4'h0; vga_b = 4'h0;
        end else if (!in_board) begin
            // Blinks once the game has ended
            if (ai_game_over) begin
                if (blink_state) begin
                    if (ai_draw) begin
                        vga_r = 4'hF; vga_g = 4'hD; vga_b = 4'h0; // Yellow = Draw
                    end else if (ai_won) begin
                        vga_r = 4'hD; vga_g = 4'h1; vga_b = 4'h1; // Red = Player Lose
                    end else begin
                        vga_r = 4'h1; vga_g = 4'hC; vga_b = 4'h3; // Green = Player win
                    end
                end else begin
                    vga_r = 4'h0; vga_g = 4'h0; vga_b = 4'h0; 
                end
            end else begin
                vga_r = 4'h0; vga_g = 4'h0; vga_b = 4'h0; 
            end
        end else begin
            // Dibujo del tablero
            if (is_dark) begin
                vga_r = 4'hB; vga_g = 4'hB; vga_b = 4'h6; // khaki 
            end else begin
                vga_r = 4'hF; vga_g = 4'hE; vga_b = 4'hC; // cream
            end

            // Ocultar cursor si el juego ya terminó
            if (is_highlighted && !ai_game_over) begin
                vga_r = 4'h8; vga_g = 4'h0; vga_b = 4'h2; // burgundy
            end 
            else if (is_dark && is_circle) begin
                case (board[board_index])
                    3'b001: begin vga_r = 4'hF; vga_g = 4'hF; vga_b = 4'hE; end 
                    3'b010: begin vga_r = 4'hE; vga_g = 4'hD; vga_b = 4'hB; end 
                    3'b011: begin vga_r = 4'h5; vga_g = 4'h3; vga_b = 4'h1; end 
                    3'b100: begin vga_r = 4'hD; vga_g = 4'h9; vga_b = 4'h8; end 
                    default: ;
                endcase
            end
        end
    end

endmodule
