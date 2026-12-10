# Damas inglesas (checkers) en Verilog: simulacion y pruebas.
# Requiere: verilator, python3 (y gtkwave solo para ver las ondas).
#
#   make tables       genera rtl/ck_tables.vh y rtl/ck_map.vh
#   make tb_vga       testbench del VGA (ondas: sim/vga.vcd)
#   make tb_checkers  testbench del tablero completo (ondas: sim/checkers.vcd)
#   make selfplay     partidas automaticas: el motor contra un humano aleatorio, comprobando
#                     que TODAS sus jugadas son legales (reglas en tools/ck_rules.py)
#   make test         corre las tres pruebas anteriores
#   make waves        abre las ondas del tablero en GTKWave
#   make clean        borra lo generado

VERILATOR ?= verilator
PYTHON    ?= python3
GAMES     ?= 12

RTL = rtl/checkers.v rtl/checkers_vga.v rtl/vga_controller.v rtl/ck_capture.v \
      rtl/ck_move_check.v rtl/ia_minimax.v rtl/ck_engine.v rtl/ck_search.v \
      rtl/ck_cand.v rtl/ck_apply.v rtl/ck_lfsr.v
VFLAGS = --binary --timing --trace -Wno-fatal -Wno-lint -Wno-style -Irtl

.PHONY: all tables tb_vga tb_checkers harness selfplay test waves clean
all: test

tables:
	$(PYTHON) tools/gen_tables.py

tb_vga:
	mkdir -p sim
	$(VERILATOR) $(VFLAGS) --top-module tb_vga tb/tb_vga.v rtl/vga_controller.v \
	    -Mdir sim/obj_vga -o tb > sim/build_vga.log 2>&1
	cd sim && ./obj_vga/tb

tb_checkers:
	mkdir -p sim
	$(VERILATOR) $(VFLAGS) --top-module tb_checkers tb/tb_checkers.v $(RTL) \
	    -Mdir sim/obj_tb -o tb > sim/build.log 2>&1
	cd sim && ./obj_tb/tb

# Arnes en C++ del motor (para selfplay y para el servidor web de la carpeta damas-inglesas-hw)
harness:
	$(VERILATOR) --cc --exe --build -Wno-fatal -Wno-lint -Wno-style -Irtl --top-module ck_top \
	    harness/ck_top.v rtl/ck_engine.v rtl/ck_search.v rtl/ck_cand.v rtl/ck_apply.v \
	    rtl/ck_lfsr.v harness/ck_main.cpp -Mdir harness/obj -o ck_harness \
	    > harness/build.log 2>&1
	cp harness/obj/ck_harness tools/ck_harness

selfplay: harness
	cd tools && $(PYTHON) test_selfplay.py $(GAMES) 1 random
	cd tools && $(PYTHON) test_selfplay.py $(GAMES) 500 greedy

test: tb_vga tb_checkers selfplay

waves:
	gtkwave sim/checkers.vcd sim/checkers.gtkw

clean:
	rm -rf sim/obj_vga sim/obj_tb harness/obj sim/*.vcd sim/*.log tools/ck_harness tools/__pycache__
