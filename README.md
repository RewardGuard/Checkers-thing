# Damas inglesas en Verilog

Motor de damas inglesas (tablero 8×8, 12 piezas por bando) escrito en Verilog sintetizable. Elige sus jugadas con una búsqueda Monte Carlo y se prueba de dos formas: con un arnés de Verilator que juega en el navegador y con partidas automáticas que revisan cada jugada con unas reglas escritas aparte en Python. El repositorio también trae `checkers.v`, una interfaz VGA con botones que todavía no está conectada al motor (ver [Estado de `checkers.v`](#estado-de-checkersv)).

Proyecto de Nodo Silicio, con síntesis en el PDK abierto GF180MCU.

## Contenido

| Archivo | Qué es |
|---|---|
| `ck_engine.v` | El motor (módulo `ck_engine`). Máquina de estados con 12 estados, tablero en *bitboards* de 32 bits y un LFSR de 16 bits. |
| `ck_tables.vh` | Tablas de casillas que `ck_engine.v` incluye con `` `include ``. Las **genera** `gen_tables.py`; no se editan a mano. |
| `gen_tables.py` | Genera `ck_tables.vh`: vecinos (`stp`), casillas de aterrizaje (`jmp`), filas de coronación (`PROM0`, `PROM1`) y posición inicial (`START0`, `START1`). |
| `ck_top.v` | *Top* del arnés: solo envuelve `ck_engine` con nombres de puerto cortos. |
| `ck_main.cpp` | Programa en C++ para Verilator. Avanza el reloj y conecta el motor con stdin/stdout (protocolo abajo). |
| `ck_rules.py` | Reglas de las damas en Python, independientes del Verilog. Las usan el servidor y las pruebas para revisar las jugadas del motor. |
| `play_server.py` | Servidor HTTP (solo `127.0.0.1`, puerto 8000 por defecto) que ejecuta `./ck_harness` y sirve el tablero. |
| `index.html` | Tablero en SVG para el navegador, con tema claro y oscuro. |
| `test_selfplay.py` | Partidas automáticas del motor contra un rival en Python; reporta jugadas ilegales, capturas omitidas y turnos atascados. |
| `synth_stat.txt` | Salida de `stat` de Yosys para `ck_engine` con la biblioteca `gf180mcu_fd_sc_mcu7t5v0`. |
| `checkers.v` | Interfaz VGA de 640×480 con 5 botones y tablero de 64 casillas. **No compila sola** (faltan módulos). |

## Requisitos

- Python 3 (solo biblioteca estándar).
- Verilator. Probado con Verilator 5.020.
- Un compilador de C++ (lo usa Verilator).

## Compilar y jugar

```bash
python3 gen_tables.py      # regenera ck_tables.vh (el del repo ya está al día)
verilator --cc --exe --build -Wno-fatal -Wno-lint -Wno-style -I. \
  --top-module ck_top ck_top.v ck_engine.v ck_main.cpp -Mdir obj_h -o ck_harness
cp obj_h/ck_harness ./ck_harness
python3 play_server.py     # abre http://localhost:8000
```

Si el puerto 8000 está ocupado: `PORT=8001 python3 play_server.py`.

En el navegador eres **azul**: empiezas en las filas de arriba y bajas. El motor es **rojo**: empieza abajo, sube y mueve primero. Toca una ficha azul y luego un destino verde. Si después de una captura la misma ficha puede capturar otra vez, puedes seguir o pulsar **Terminar turno**. El servidor revisa cada jugada del motor con `ck_rules.py`; si alguna fuera ilegal, aparece un aviso en la página.

## Pruebas

```bash
python3 test_selfplay.py 30 1 random    # 30 partidas, semillas 1..30, rival aleatorio
python3 test_selfplay.py 15 500 greedy  # 15 partidas, semillas 500..514, rival que corona si puede
```

Argumentos: `[partidas] [semilla inicial] [random|greedy]`. Por cada partida imprime el resultado, los turnos, las sub-jugadas de cada bando, las piezas que quedan y el número de errores.

Resultado al ejecutar los dos comandos con Verilator 5.020 (4 de diciembre de 2026): **el motor ganó las 45 partidas y no hizo ninguna jugada ilegal** (`errors=0` en todas). Las partidas duraron de 16 a 45 turnos.

## Cómo funciona el motor

### Tablero

- Solo se guardan las 32 casillas oscuras, numeradas de 0 a 31 por filas. La fila 0 está arriba. Son oscuras las casillas con `(fila + columna)` impar.
- Hay cuatro *bitboards* de 32 bits para el tablero real: hombres y damas del motor (`mm`, `mk`) y del rival (`om`, `ok`). Hay otros cuatro iguales (`wmm`, `wmk`, `wom`, `wok`) para las simulaciones.
- Las direcciones son `d = 0..3`: (−1,−1), (−1,+1), (+1,−1), (+1,+1). El índice `k = casilla*4 + d` (7 bits, 128 valores) recorre todas las parejas casilla-dirección.
- Bando 0 = motor: empieza en las filas 5–7, sus hombres usan `d = 0,1` y coronan en la fila 0. Bando 1 = humano: empieza en las filas 0–2, usa `d = 2,3` y corona en la fila 7.

### Reglas que aplica

- Los hombres mueven en diagonal hacia delante y las damas en las cuatro diagonales, siempre una casilla (no hay damas "voladoras").
- La captura es obligatoria: si existe alguna, solo se consideran capturas.
- En una cadena de capturas el motor juega una sub-jugada por vez y solo puede seguir con la misma pieza. Termina la cadena cuando esa pieza ya no puede capturar.
- Un hombre que llega a la última fila corona y su turno acaba ahí.
- El motor gana si el rival se queda sin piezas. Pierde si se queda sin piezas o sin jugadas legales. Hay empate a las 400 sub-jugadas, contando ambos bandos.

### Elección de jugada (Monte Carlo)

1. **S_PA**: recorre los 128 índices del tablero real para saber si hay alguna captura.
2. **S_ROOT**: recorre otra vez los 128 índices. Cada sub-jugada legal es un candidato.
3. Para cada candidato hace **20 simulaciones de 7 medias jugadas**, alternando bandos y empezando por el rival. En cada media jugada:
   - **S_RO_PA**: 128 ciclos para saber si hay captura en el tablero de la simulación.
   - **S_RO_SAMP**: toma un índice inicial al azar (`lfsr[6:0]`) y avanza hasta la primera jugada legal.
   - **S_RO_APPLY**: la juega.
4. **Puntuación** = capturas propias − capturas del rival en las 20 simulaciones, más 20 si el candidato es una captura (1 por simulación). La puntuación se guarda con signo en 8 bits.
5. **S_EMIT** juega el candidato con mayor puntuación. Si empatan, se queda el primero encontrado.

### Latencia

Cada candidato cuesta como máximo unos 2 + 20 × (2 + 7 × 257) ≈ 36 000 ciclos. En la posición inicial, con 7 jugadas legales, medí **176 184 ciclos** hasta la primera jugada del motor (unos 25 000 por candidato). A 50 MHz eso serían unos 3,5 ms. Este número sale de la simulación en Verilator; no hay análisis de tiempos del circuito.

### Interfaz de `ck_engine`

| Puerto | Dir. | Bits | Significado |
|---|---|---|---|
| `clk`, `rst_n` | in | 1 + 1 | Reloj; reset asíncrono activo en bajo. |
| `opp_valid` | in | 1 | Pulso: hay una sub-jugada del rival en `opp_*`. |
| `opp_from`, `opp_to`, `opp_mid` | in | 5 c/u | Casillas 0–31: origen, destino y casilla saltada. |
| `opp_jump` | in | 1 | La sub-jugada es una captura. |
| `opp_end` | in | 1 | Pulso: el rival terminó su turno. |
| `out_valid` | out | 1 | Pulso: el motor jugó la sub-jugada que muestran `out_*`. |
| `out_from`, `out_to`, `out_mid`, `out_jump` | out | 5+5+5+1 | Igual que `opp_*`. |
| `out_end` | out | 1 | El turno del motor terminó (puede llegar junto con `out_valid` o solo). |
| `my_turn`, `game_over`, `won`, `draw` | out | 1 c/u | Estado de la partida. |

Son 42 bits de puerto en total. El parámetro `SEED` (16 bits, distinto de cero, por defecto `16'hACE1`) es la semilla del LFSR.

### Protocolo del arnés (`ck_main.cpp`)

Salida (una línea por evento):

```
E from to jump mid end   sub-jugada del motor
E - - - - 1              el motor termina su turno sin mover
TURN H                   turno del humano
END r                    fin: 1 gana el motor, 0 gana el humano, 2 empate
```

Entrada:

```
M from to jump mid end   sub-jugada del humano; end=1 termina el turno
X                        el humano termina su turno sin mover
```

## Síntesis (GF180MCU)

`synth_stat.txt` tiene la salida de Yosys para `ck_engine` con la biblioteca de celdas `gf180mcu_fd_sc_mcu7t5v0` (7 tracks, 5 V):

| Métrica | Valor |
|---|---|
| Celdas | 3 566 |
| Flip-flops | 419 (361 `dffrnq` + 58 `dffsnq`) |
| Área de celdas | 89 355,6 µm² ≈ **0,089 mm²** |
| Parte secuencial | 31 527,5 µm² (35,3 %) |

Es solo área de celdas después de la síntesis. No incluye *place and route*, utilización, *pads* ni frecuencia máxima. El script de Yosys que produjo el archivo no está en el repositorio, así que esta cifra no se puede reproducir tal cual.

## Estado de `checkers.v`

`checkers.v` (módulo `checkers`) es otra interfaz para una placa con monitor VGA y 5 botones (`btn_up/down/left/right/select`). Divide el reloj de 50 MHz entre dos para tener 25 MHz de píxel y dibuja casillas de 32×32 píxeles con cursor. Tiene 7 entradas y 14 salidas (`vga_r/g/b` de 4 bits, `vga_hs`, `vga_vs`). Hoy **no está integrada con el motor**:

- Instancia `vga_controller` e `ia_minimax`, pero ninguno de los dos está en el repositorio. `verilator --lint-only checkers.v` falla con "Cannot find file containing module".
- `ia_minimax` espera otra interfaz: un tablero de 64 casillas × 3 bits (192 bits) y casillas de 6 bits. `ck_engine` usa 32 casillas de 5 bits, sub-jugadas y `rst_n` activo en bajo. Para conectarlos hace falta un adaptador.
- Las convenciones son distintas: en `checkers.v` el humano mueve primero y la IA ocupa las filas de arriba. En `ck_engine` el motor (bando 0) mueve primero desde las filas de abajo.
- Las reglas del lado humano están incompletas: no obliga a capturar y solo permite una captura por turno (no hay cadenas).
- Los botones no tienen antirrebote ni detección de flanco. Mientras se mantiene pulsado un botón, el cursor se mueve en cada ciclo de 25 MHz.

## Limitaciones conocidas del motor

- **Puntuación por sub-jugada.** Cada captura de una cadena se evalúa por separado y vale 1, así que los candidatos de una cadena suelen empatar. Falta puntuar la cadena completa.
- **Simulaciones sin cadenas.** Dentro de una simulación los bandos se alternan después de cada sub-jugada; no se obliga a continuar una cadena de capturas.
- **Muestreo sesgado.** En las simulaciones no se elige una jugada uniformemente al azar: se toma la primera jugada legal a partir de un índice aleatorio. Las jugadas que vienen justo después de un hueco largo de índices ilegales salen más seguido.
- **Cadenas opcionales para el humano.** El servidor y `test_selfplay.py` dejan que el humano termine una cadena aunque pueda seguir capturando (el botón **Terminar turno**; el rival de prueba lo hace el 50 % de las veces). En las damas inglesas oficiales hay que completar la cadena. El motor sí la completa siempre.
- **Rivales débiles.** Solo se ha probado contra un rival aleatorio y otro que prefiere coronar. No hay pruebas contra un motor fuerte ni contra posiciones de referencia.
- **Sin verificación formal ni testbench en Verilog.** La revisión de jugadas se hace desde Python, a través del arnés de Verilator.
