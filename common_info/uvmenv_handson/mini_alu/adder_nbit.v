module adder_nbit #(
    parameter WIDTH = 3
)(
    input  [WIDTH-1:0] x,
    input  [WIDTH-1:0] y,
    input              cin,
    output [WIDTH-1:0] s,
    output             cout
);

    // From c[0] to c[WIDTH-2] are intermediate carries; c[WIDTH-1] is cout
    wire [WIDTH:0] c;

    assign c[0] = cin;
    assign cout = c[WIDTH];

    genvar i;
    generate
        for (i = 0; i < WIDTH; i = i + 1) begin : gen_full_adders
            full_adder fa (
                .x    (x[i]),
                .y    (y[i]),
                .cin  (c[i]),
                .sum  (s[i]),
                .cout (c[i+1])
            );
        end
    endgenerate

endmodule

