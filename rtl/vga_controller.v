// VGA 640x480 @ 60 Hz timing. Advances on pix_en (25 MHz pixel rate from clk_sys/2).
module vga_controller (
    input  wire       clk,
    input  wire       rst,
    input  wire       pix_en,
    output wire [9:0] x,
    output wire [9:0] y,
    output wire       hsync,
    output wire       vsync,
    output wire       video_on
);
    reg [9:0] h = 10'd0;   // 0..799
    reg [9:0] v = 10'd0;   // 0..524

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            h <= 10'd0;
            v <= 10'd0;
        end else if (pix_en) begin
            if (h == 10'd799) begin
                h <= 10'd0;
                v <= (v == 10'd524) ? 10'd0 : v + 10'd1;
            end else begin
                h <= h + 10'd1;
            end
        end
    end

    assign x        = h;
    assign y        = v;
    assign video_on = (h < 10'd640) && (v < 10'd480);
    assign hsync    = ~((h >= 10'd656) && (h < 10'd752));   // active low
    assign vsync    = ~((v >= 10'd490) && (v < 10'd492));   // active low
endmodule
