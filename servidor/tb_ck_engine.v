`timescale 1ns/1ps

module tb_ck_engine;
    reg        clk = 0, rst_n = 0;
    reg        opp_valid = 0, opp_jump = 0, opp_end = 0;
    reg  [4:0] opp_from = 0, opp_to = 0, opp_mid = 0;
    wire       out_valid, out_jump, out_end, my_turn, game_over, won, draw;
    wire [4:0] out_from, out_to, out_mid;

    ck_engine #(.SEED(16'hACE1)) dut (
        .clk(clk), .rst_n(rst_n),
        .opp_valid(opp_valid), .opp_from(opp_from), .opp_to(opp_to),
        .opp_jump(opp_jump), .opp_mid(opp_mid), .opp_end(opp_end),
        .out_valid(out_valid), .out_from(out_from), .out_to(out_to),
        .out_mid(out_mid), .out_jump(out_jump), .out_end(out_end),
        .my_turn(my_turn), .game_over(game_over), .won(won), .draw(draw)
    );

    always #10 clk = ~clk;   // 50 MHz

    // Archivo para GTKWave
    initial begin
        $dumpfile("ck_engine.vcd");
        $dumpvars(0, tb_ck_engine);   // todo, incluido el DUT por dentro
    end

    // Imprime cada jugada del motor
    always @(posedge clk)
        if (out_valid)
            $display("[%0t] ENGINE: %0d -> %0d  jump=%b mid=%0d end=%b",
                     $time, out_from, out_to, out_jump, out_mid, out_end);

    // Jugada humana (un sub-movimiento simple que termina el turno)
    task human_move(input [4:0] f, input [4:0] t);
        begin
            @(negedge clk);
            opp_valid = 1; opp_from = f; opp_to = t;
            opp_jump  = 0; opp_mid  = 0; opp_end = 1;
            @(negedge clk);
            opp_valid = 0; opp_end = 0;
            $display("[%0t] HUMAN : %0d -> %0d", $time, f, t);
        end
    endtask

    // Espera a que el motor termine su turno
    task wait_engine_turn;
        begin
            @(negedge clk);
            while (!out_end) @(negedge clk);
        end
    endtask

    initial begin
        #55 rst_n = 1;              // suelta el reset

        wait_engine_turn;           // el motor mueve primero
        human_move(5'd11, 5'd15);   // humano: casilla 11 -> 15
        wait_engine_turn;

        #1000;
        $display("game_over=%b won=%b draw=%b", game_over, won, draw);
        $finish;
    end

    // Seguro contra que se cuelgue
    initial begin
        #200_000_000;
        $display("TIMEOUT");
        $finish;
    end
endmodule
