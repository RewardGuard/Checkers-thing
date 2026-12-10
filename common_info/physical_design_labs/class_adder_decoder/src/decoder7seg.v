module decoder7seg(
    input      [3:0] hex,
    output reg [6:0] leds
);

    always @(*) begin
        case (hex)
            //               ABCDEFG
            4'd0: leds  = 7'b1111110; // 0000
            4'd1: leds  = 7'b0110000; // 0001
            4'd2: leds  = 7'b1101101; // 0010
            4'd3: leds  = 7'b1111001; // 0011
            4'd4: leds  = 7'b0110011; // 0100
            4'd5: leds  = 7'b1011011; // 0101
            4'd6: leds  = 7'b1011111; // 0110
            4'd7: leds  = 7'b1110000; // 0111
            4'd8: leds  = 7'b1111111; // 1000
            4'd9: leds  = 7'b1111011; // 1001
            4'd10: leds = 7'b1110111; // 1010
            4'd11: leds = 7'b1111100; // 1011
            4'd12: leds = 7'b0111001; // 1100
            4'd13: leds = 7'b1011110; // 1101
            4'd14: leds = 7'b1111001; // 1110
            4'd15: leds = 7'b1110001; // 1111
            default: leds = 7'b0000000;
        endcase
    end
endmodule
