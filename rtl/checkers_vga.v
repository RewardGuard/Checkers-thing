// Board renderer: 8x8 squares of 32x32 pixels in the top-left corner, pieces as circles,
// the cursor as a burgundy square. board_flat holds 64 squares of 3 bits (index*3).
module checkers_vga (
    input  wire [9:0]   vga_x,
    input  wire [9:0]   vga_y,
    input  wire         video_on,
    input  wire [191:0] board_flat,
    input  wire [2:0]   cursor_x,
    input  wire [2:0]   cursor_y,
    output reg  [3:0]   vga_r,
    output reg  [3:0]   vga_g,
    output reg  [3:0]   vga_b
);
    wire [4:0] grid_x  = vga_x[9:5];
    wire [4:0] grid_y  = vga_y[9:5];
    wire [4:0] local_x = vga_x[4:0];
    wire [4:0] local_y = vga_y[4:0];

    wire       in_board    = (grid_x < 5'd8) && (grid_y < 5'd8);
    wire [5:0] board_index = {grid_y[2:0], grid_x[2:0]};
    wire       is_dark     = ((grid_x[2:0] + grid_y[2:0]) % 2 == 1);
    wire       is_highlighted = (grid_x[2:0] == cursor_x) && (grid_y[2:0] == cursor_y);

    wire [4:0] dx = (local_x > 16) ? (local_x - 16) : (16 - local_x);
    wire [4:0] dy = (local_y > 16) ? (local_y - 16) : (16 - local_y);
    wire       is_circle = (dx + dy < 12);

    wire [2:0] piece = board_flat[(board_index * 3) +: 3];

    always @(*) begin
        if (!video_on || !in_board) begin
            vga_r = 4'h0; vga_g = 4'h0; vga_b = 4'h0;
        end else begin
            if (is_dark) begin
                vga_r = 4'hB; vga_g = 4'hB; vga_b = 4'h6;     // khaki
            end else begin
                vga_r = 4'hF; vga_g = 4'hE; vga_b = 4'hC;     // cream
            end
            if (is_highlighted) begin
                vga_r = 4'h8; vga_g = 4'h0; vga_b = 4'h2;     // burgundy cursor
            end else if (is_dark && is_circle) begin
                case (piece)
                    3'd1: begin vga_r = 4'hF; vga_g = 4'hF; vga_b = 4'hE; end   // human man
                    3'd2: begin vga_r = 4'hE; vga_g = 4'hD; vga_b = 4'hB; end   // human king
                    3'd3: begin vga_r = 4'h5; vga_g = 4'h3; vga_b = 4'h1; end   // AI man
                    3'd4: begin vga_r = 4'hD; vga_g = 4'h9; vga_b = 4'h8; end   // AI king
                    default: ;
                endcase
            end
        end
    end
endmodule
