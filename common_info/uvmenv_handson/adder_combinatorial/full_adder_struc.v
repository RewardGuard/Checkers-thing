module full_adder(
    input  x,   // operand x
    input  y,   // operand y
    input  cin, // carry in
    output sum, // sum
    output cout // carry out
);

    wire sum_1;
    wire carry_1;
    wire carry_2;
    
    half_adder ha1(
        .x(x),
        .y(y),
        .s(sum_1),
        .c(carry_1)
    );

    half_adder ha2(
        .x(cin),
        .y(sum_1),
        .s(sum),
        .c(carry_2)
    );

    assign cout = carry_1 | carry_2;

endmodule
