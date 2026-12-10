module adder_decoder_tb;

// Instantiate POWER and GROUND SIGNALS inputs, outputs, clocks and other registers here...

supply1 VDD;
supply0 VSS;

reg [2:0] x;
reg [2:0] y;
reg [6:0] leds;

adder_decoder uut (
    // other connections here... (design signals)
    .x(x),
    .y(y),
    .leds(leds)
);

// Include any other logic needed to interface with the UUT

initial begin
    $dumpfile("adder_decoder.vcd");
    $dumpvars(0, uut);
    x = 3'b000;
    y = 3'b000;
    #10;
    x = 3'b001;
    y = 3'b010;
    #10;
    x = 3'b010;
    y = 3'b010;
    #10;
    x = 3'b111;
    y = 3'b000; 
    $finish;
end

endmodule
