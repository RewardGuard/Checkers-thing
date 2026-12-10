# Damas inglesas en Verilog (GF180MCU) - equipo GCDS

Damas inglesas 8x8 (captura obligatoria, cadenas de saltos, coronacion) con salida VGA y una IA
Monte Carlo en hardware. Los fuentes que se deben revisar estan en `rtl/` (RTL) y `tb/` (testbench).

## Jerarquia de modulos (`docs/diagrama_modulos.svg`)

```
checkers                 rtl/checkers.v        top: tablero, cursor, reglas del humano, turnos
 |- vga_controller       rtl/vga_controller.v  temporizacion VGA 640x480
 |- checkers_vga         rtl/checkers_vga.v    pixeles del tablero
 |- ck_capture (x2)      rtl/ck_capture.v      capturas en el tablero (captura obligatoria, cadenas)
 |- ck_move_check        rtl/ck_move_check.v   jugada legal del humano
 '- ia_minimax            rtl/ia_minimax.v      adaptador de la IA (tablero 64 <-> 32 casillas)
     '- ck_engine         rtl/ck_engine.v       motor: protocolo
         '- ck_search     rtl/ck_search.v       FSM Monte Carlo, tableros, 20 partidas x 7 jugadas
             |- ck_lfsr   rtl/ck_lfsr.v         numeros aleatorios
             |- ck_cand   rtl/ck_cand.v (x2)    evaluador de paso/salto legal
             '- ck_apply  rtl/ck_apply.v (x3)   aplica una jugada y corona
```
Tablas generadas: `rtl/ck_tables.vh` (casillas, saltos) y `rtl/ck_map.vh` (64 <-> 32). Se regeneran con `make tables`.

## Archivos

| Ruta | Que es |
|---|---|
| `rtl/` | RTL en Verilog (lo obligatorio) |
| `tb/tb_checkers.v` | testbench del tablero completo: jugada ilegal (se rechaza), jugada legal y respuesta de la IA. Ondas en `sim/checkers.vcd` |
| `tb/tb_vga.v` | testbench VGA: un cuadro 800x525, pixeles visibles y pulsos de sincronia. Ondas en `sim/vga.vcd` |
| `tools/ck_rules.py` | reglas de las damas en Python, independientes del Verilog (para verificar) |
| `tools/test_selfplay.py` | partidas automaticas: el motor contra un humano aleatorio, verificando que TODAS sus jugadas son legales |
| `tools/gen_tables.py` | genera `rtl/ck_tables.vh` y `rtl/ck_map.vh` |
| `harness/` | arnes en C++ (Verilator) del motor, para `test_selfplay.py` |
| `sim/checkers.gtkw` | senales ya elegidas para abrir las ondas en GTKWave |
| `librelane/config.json` | configuracion de LibreLane (GF180MCU D, celdas 7t5v0) |
| `docs/` | diagrama de modulos y resumen del resultado de LibreLane (`signoff.md`) |
| `gds/checkers_16MHz.gds` | GDS de este RTL (ver "Resultado fisico") |

## Como correr (requiere verilator y python3; gtkwave solo para ver ondas)

```bash
make tb_vga        # testbench VGA
make tb_checkers   # testbench del tablero (genera sim/checkers.vcd)
make selfplay      # partidas automaticas, comprueba legalidad de cada jugada del motor
make test          # las tres
make waves         # abre sim/checkers.vcd en GTKWave
make clean
```
Resultado esperado: `frame: ... errors=0`; `after illegal try: board[41]=0 ... board[40]=1`; y todas las
partidas de `selfplay` con `errors=0`.

## Resultado fisico (LibreLane, `docs/signoff.md`)

- DRC (Magic) 0, LVS 0, XOR 0, antenas 0. Area: 0.32 mm2 de celdas, 0.73 mm2 de die.
- Timing: a 40 ns NO cierra en la esquina lenta (ss, 125 C, 4.5 V): -17.3 ns. Medido con OpenSTA sobre el mismo
  layout, a 62 ns (16 MHz) cierra con +4.7 ns. Es decir, este GDS es valido hasta unos 16 MHz.
- No se ejecuto el DRC de KLayout (falta `KLAYOUT_DRC_RUNSET`).
- Limite: el VGA 640x480 a 60 Hz necesita ~25 MHz de pixel; a 16 MHz no cumple la norma VGA.

## Limitaciones conocidas

- Las 20 muestras por jugada se hacen a nivel de sub-jugada (cada captura cuenta 1), asi que empatan.
- Las simulaciones de la IA alternan jugadas sin respetar la obligacion de seguir una cadena de saltos.
- Solo se probo contra rivales debiles (aleatorio y uno que prefiere coronar).
- Los botones no tienen antirrebote ni hay pines asignados.

## Archivos antiguos en la raiz del repo

`checkers.v`, `ck_engine.v`, `ck_top.v`, `ck_main.cpp`, `ck_tables.vh`, `gen_tables.py`, `ck_rules.py`, `test_selfplay.py`,
`index.html`, `play_server.py` y `synth_stat.txt` son versiones anteriores (motor en un solo archivo y servidor web).
La version vigente y modular es la de `rtl/`, `tb/` y `tools/`. `checkers.gds` de la raiz viene de otra
corrida de LibreLane del laboratorio.
