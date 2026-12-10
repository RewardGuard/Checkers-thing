module adder_decoder (
    input  [2:0] x,
    input  [2:0] y,
    output [6:0] leds
);

    wire [2:0] sum;
    wire       cout;
    wire [3:0] total_sum;

    // Instance adder 3 bit
    adder_3bit u_adder_3bit (
        .x    (x),
        .y    (y),
        .cin  (1'b0),
        .s    (sum),
        .cout (cout)
    );

    // Concat carry out and sum to make a 4bit signal
    assign total_sum = {cout, sum};

    // Instance 7 segments decoder
    decoder7seg u_decoder7seg (
        .hex  (total_sum),
        .leds (leds)
    );

endmodule

