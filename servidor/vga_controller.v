// VGA 640x480@60Hz, pixel clock 25 MHz (modelo simple para simulacion)
module vga_controller (
    input  wire       clk_25mhz,
    input  wire       rst,
    output wire [9:0] x,
    output wire [9:0] y,
    output wire       hsync,
    output wire       vsync,
    output wire       video_on
);
    localparam H_VIS=640, H_FP=16, H_SYNC=96, H_BP=48, H_TOT=800;
    localparam V_VIS=480, V_FP=10, V_SYNC=2,  V_BP=33, V_TOT=525;

    reg [9:0] hc = 0, vc = 0;
    always @(posedge clk_25mhz or posedge rst) begin
        if (rst) begin hc <= 0; vc <= 0; end
        else if (hc == H_TOT-1) begin
            hc <= 0;
            vc <= (vc == V_TOT-1) ? 10'd0 : vc + 10'd1;
        end else hc <= hc + 10'd1;
    end

    assign x        = hc;
    assign y        = vc;
    assign hsync    = ~((hc >= H_VIS+H_FP) && (hc < H_VIS+H_FP+H_SYNC));
    assign vsync    = ~((vc >= V_VIS+V_FP) && (vc < V_VIS+V_FP+V_SYNC));
    assign video_on = (hc < H_VIS) && (vc < V_VIS);
endmodule
