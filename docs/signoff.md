# Resultado de LibreLane (GF180MCU D, celdas 7t5v0)

Run: `librelane/runs/RUN_2026-11-27_21-02-20` (SDC a 40 ns, `RSZ_CORNERS=nom_ss_125C_4v50`,
celdas de retardo `dly*` excluidas).

| Comprobacion | Resultado |
|---|---|
| DRC (Magic) | 0 errores |
| DRC (KLayout) | no ejecutado (falta `KLAYOUT_DRC_RUNSET`) |
| LVS | 0 errores |
| XOR GDS | 0 diferencias |
| Antenas | 0 redes violadas |
| Area celdas / die | 0,318 mm2 / 0,734 mm2 |
| Hold peor caso | +0,02 ns (justo) |
| Setup a 40 ns | NO cierra en ss: -17,3 ns (tt +8,2 ns, ff cierra) |
| Setup a 62 ns, ss 125C 4,5V, parasitos max | +4,7 ns, TNS 0 (medido con OpenSTA sobre este layout) |

Conclusion: este GDS es valido para un reloj de hasta ~16 MHz (periodo >= ~58 ns) en el peor caso.
Limite: el VGA 640x480 a 60 Hz necesita un reloj de pixel de ~25 MHz, asi que a 16 MHz no cumple la norma VGA.
