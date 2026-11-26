# Damas inglesas en Verilog

Motor de damas inglesas (8×8, captura obligatoria, cadenas de saltos y coronación) escrito en Verilog, con un tablero jugable en el navegador.

- `ck_engine.v`: el motor. Elige sus jugadas con una búsqueda Monte Carlo: para cada jugada legal, 20 partidas simuladas de 7 jugadas; puntúa capturas propias menos las del rival.
- `ck_top.v`, `ck_main.cpp`: arnés que compila el motor con Verilator y habla por tuberías.
- `ck_rules.py`: reglas en Python, independientes del Verilog; comprueban cada jugada del motor.
- `gen_tables.py`: genera `ck_tables.vh` (tablas de casillas).
- `play_server.py` + `index.html`: servidor y tablero en el navegador.
- `test_selfplay.py`: partidas automáticas que verifican que todas las jugadas del motor son legales.

## Jugar

Requiere Verilator y Python 3.

```bash
python3 gen_tables.py
verilator --cc --exe --build -Wno-fatal -Wno-lint -Wno-style -I. --top-module ck_top ck_top.v ck_engine.v ck_main.cpp -Mdir obj_h -o ck_harness
cp obj_h/ck_harness ./ck_harness
python3 play_server.py        # abre http://localhost:8000
```

Eres azul (arriba) y el motor es rojo (mueve primero).

## Pruebas

```bash
python3 test_selfplay.py 30 1 random   # 30 partidas contra un humano aleatorio
python3 test_selfplay.py 15 500 greedy
```

## Limitaciones

- Las 20 muestras por jugada se hacen a nivel de sub-jugada: cada captura cuenta 1, así que las muestras empatan. Puntuar la cadena completa de capturas está pendiente.
- Las simulaciones alternan jugadas sin respetar la obligación de seguir una cadena de saltos.
- Solo se han medido partidas contra rivales débiles (aleatorio y uno que prefiere coronar).
- Área en GF180 (yosys, lib 7t 5V0): unos 0,089 mm² de celdas estándar.
