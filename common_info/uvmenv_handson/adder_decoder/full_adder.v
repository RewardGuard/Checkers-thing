module full_adder (
    input  x,   // operand x
    input  y,   // operand y
    input  cin, // carry in
    output sum, // sum
    output cout // carry out
);

    wire x_xor_y;

    assign x_xor_y  = x ^ y;
    assign sum      = x_xor_y ^ cin;
    assign cout     = (x & y) | (x_xor_y & cin);

endmodule
