// VGA timing testbench: checks the 640x480 frame (800x525 total) and the sync pulses.
`timescale 1ns/1ps
module tb_vga;
    reg clk = 1'b0, rst = 1'b1, pix = 1'b0;
    wire [9:0] x, y;
    wire hsync, vsync, on;
    always #5 clk = ~clk;
    always @(posedge clk) pix <= ~pix;

    vga_controller u (.clk(clk), .rst(rst), .pix_en(pix), .x(x), .y(y),
                      .hsync(hsync), .vsync(vsync), .video_on(on));

    integer lines = 0, frames = 0, pixels_on = 0, hs_low = 0, vs_low = 0, errors = 0;
    reg [9:0] last_y = 0;
    initial begin
        $dumpfile("../sim/vga.vcd");
        $dumpvars(0, tb_vga);
        repeat (4) @(posedge clk);
        rst = 0;
        // one full frame: 800*525 pixel-enables = 1,050,000 clocks of pix_en at 2 clk each
        repeat (2 * 800 * 525 + 10) @(posedge clk);
        if (pixels_on != 640 * 480) errors = errors + 1;
        if (hs_low != 96 * 525) errors = errors + 1;
        if (vs_low != 2 * 800) errors = errors + 1;
        $display("frame: visible pixels=%0d (expect %0d), hsync low pixels=%0d (expect %0d), vsync low pixels=%0d (expect %0d), errors=%0d",
                 pixels_on, 640*480, hs_low, 96*525, vs_low, 2*800, errors);
        $finish;
    end

    // count one frame, starting at x=0, y=0 and stopping when it wraps again
    reg armed = 1'b0, done = 1'b0;
    always @(posedge clk) if (!rst && pix && !done) begin
        if (!armed && x == 0 && y == 0) armed = 1'b1;
        if (armed) begin
            if (on) pixels_on = pixels_on + 1;
            if (!hsync) hs_low = hs_low + 1;
            if (!vsync) vs_low = vs_low + 1;
            if (x == 799 && y == 524) done = 1'b1;
        end
    end
endmodule
