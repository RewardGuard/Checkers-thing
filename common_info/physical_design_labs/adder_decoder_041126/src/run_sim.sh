#!/bin/sh
#### Variables section
# -> GL_NETLIST is the verilog gate level from the implementation
# -> TB is the name of the TB
# -> VCD is the dump file from tb and corresponds to simulation

#Edit the next 3 lines acording to your path :) !

GL_NETLIST=/foss/designs/adder_decoder_041126/runs/GLS/final/pnl/adder_decoder.pnl.v
TB=/foss/designs/adder_decoder_041126/src/adder_decoder_tb.v
VCD=adder_decoder.vcd

## END OF USER INFO


## NO MODIFY!!

## Export the verilog primitives and the verilog for all cells in the PDK...

export PRIMITIVES=/foss/pdks/gf180mcuD/libs.ref/gf180mcu_fd_sc_mcu7t5v0/verilog/primitives.v
export CELLS=/foss/pdks/gf180mcuD/libs.ref/gf180mcu_fd_sc_mcu7t5v0/verilog/gf180mcu_fd_sc_mcu7t5v0.v

#compile the simulation

mkdir -p gl_sim

iverilog -o gl_sim/sim -g2012 -DFUNCTIONAL -DSIM -DGL -DUNIT_DELAY="#1" -DUSE_POWER_PINS -I . $PRIMITIVES $CELLS $GL_NETLIST $TB && echo "Running simulation" && ./gl_sim/sim && mv $VCD gl_sim/$VCD 
