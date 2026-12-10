// 16-bit Fibonacci LFSR (taps 16,14,13,11). Seed must be nonzero.
module ck_lfsr #(
    parameter [15:0] SEED = 16'hACE1
) (
    input  wire        clk,
    input  wire        rst_n,
    output reg  [15:0] q
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) q <= SEED;
        else        q <= {q[14:0], q[15] ^ q[13] ^ q[12] ^ q[10]};
    end
endmodule
