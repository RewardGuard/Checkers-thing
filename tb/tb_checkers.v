// Testbench for the whole board: a legal human move, an illegal one that must be
// refused, then the AI's answer. Dumps waves to ../sim/checkers.vcd.
`timescale 1ns/1ps
module tb_checkers;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg btn_up = 0, btn_down = 0, btn_left = 0, btn_right = 0, btn_select = 0;
    wire [3:0] vga_r, vga_g, vga_b;
    wire vga_hs, vga_vs;

    checkers dut (
        .clk_sys(clk), .rst(rst),
        .btn_up(btn_up), .btn_down(btn_down), .btn_left(btn_left), .btn_right(btn_right),
        .btn_select(btn_select),
        .vga_r(vga_r), .vga_g(vga_g), .vga_b(vga_b), .vga_hs(vga_hs), .vga_vs(vga_vs));

    always #5 clk = ~clk;

    // Button masks: {up, down, left, right, select}
    localparam [4:0] UP = 5'b10000, DOWN = 5'b01000, LEFT = 5'b00100,
                     RIGHT = 5'b00010, SEL = 5'b00001;

    // One button press: held for 2 clocks (one edge is seen by the edge detector).
    task press;
        input reg [4:0] which;   // {up, down, left, right, select}
        begin
            {btn_up, btn_down, btn_left, btn_right, btn_select} = which;
            repeat (2) @(posedge clk);
            {btn_up, btn_down, btn_left, btn_right, btn_select} = 5'b0;
            repeat (2) @(posedge clk);
        end
    endtask

    task move_cursor_to;   // from the current square to (x,y) using single presses
        input [2:0] x;
        input [2:0] y;
        integer n;
        begin
            n = 0;
            while ((dut.cursor_x != x || dut.cursor_y != y) && n < 40) begin
                if (dut.cursor_x > x)      press(LEFT);
                else if (dut.cursor_x < x) press(RIGHT);
                else if (dut.cursor_y > y) press(UP);
                else                       press(DOWN);
                n = n + 1;
            end
            if (n >= 40) $display("ERROR: cursor did not reach (%0d,%0d)", x, y);
        end
    endtask

    task show_board;
        integer r, c;
        begin
            for (r = 0; r < 8; r = r + 1) begin
                $write("  ");
                for (c = 0; c < 8; c = c + 1) begin
                    case (dut.board[r*8+c])
                        3'd0: $write(".");
                        3'd1: $write("h");
                        3'd2: $write("H");
                        3'd3: $write("a");
                        3'd4: $write("A");
                        default: $write("?");
                    endcase
                end
                $display("");
            end
        end
    endtask

    integer t;
    initial begin
        // Waves: the board-level signals only, and only around the human move and the
        // first AI sub-moves. Dumping every signal for a whole AI turn is tens of GB.
        $dumpfile("../sim/checkers.vcd");
        $dumpvars(1, tb_checkers.dut);
        $dumpoff;
        repeat (4) @(posedge clk);
        rst = 0;
        repeat (4) @(posedge clk);
        $dumpon;
        $display("start: turno=%0d (0 = human)", dut.turno);
        show_board;

        // 1. Illegal: a man moves down (backwards) from (5,0) to (6,1). Must be refused.
        move_cursor_to(3'd0, 3'd5);
        press(SEL);                            // select (5,0)
        move_cursor_to(3'd1, 3'd6);
        press(SEL);                            // try (6,1)
        $display("after illegal try: board[41]=%0d (expect 0), board[40]=%0d (expect 1), sel=%0d",
                 dut.board[41], dut.board[40], dut.sel);
        move_cursor_to(3'd1, 3'd5);            // leave selection in place

        // 2. Legal: (5,0) -> (4,1).
        move_cursor_to(3'd0, 3'd5);
        press(SEL);
        move_cursor_to(3'd1, 3'd4);
        press(SEL);
        $display("human moved: turno=%0d board[33]=%0d board[40]=%0d", dut.turno, dut.board[33], dut.board[40]);

        // 3. Wait for the AI's turn to finish. Waves stop after 20000 clocks of it.
        t = 0;
        while (dut.turno == 1'b1 && t < 4000000) begin
            @(posedge clk);
            t = t + 1;
            if (t == 20000) $dumpoff;
        end
        $display("AI finished after %0d clocks: turno=%0d moves=%0d", t, dut.turno, dut.moves_cnt);
        show_board;
        repeat (20) @(posedge clk);
        $finish;
    end
endmodule
