module half_adder(
    input x,  // operand x
    input y,  // operand y
    output s, // sum
    output c  // carry
);

    assign s = x ^ y;
    assign c = x & y;

endmodule

