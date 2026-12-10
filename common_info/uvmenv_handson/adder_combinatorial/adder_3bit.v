module adder_3bit (
    input  [2:0] x,
    input  [2:0] y,
    input        cin,
    output [2:0] s,
    output       cout
);

    wire [2:0] c; // c[0] y c[1] are intermediate carries; c[2] is cout

    // Stage 0 (LSB)
    full_adder fa0 (
        .x    (x[0]),
        .y    (y[0]),
        .cin  (cin),
        .sum  (s[0]),
        .cout (c[0])
    );

    // Stage 1
    full_adder fa1 (
        .x    (x[1]),
        .y    (y[1]),
        .cin  (c[0]),
        .sum  (s[1]),
        .cout (c[1])
    );

    // Stage 2 (MSB)
    full_adder fa2 (
        .x    (x[2]),
        .y    (y[2]),
        .cin  (c[1]),
        .sum  (s[2]),
        .cout (c[2])
    );

    assign cout = c[2];

endmodule

