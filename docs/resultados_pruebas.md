# Resultados de Pruebas — Evidencia de Simulación (UART → Parser → PWM → TX)

**Proyecto:** Generador PWM controlado vía UART (Verilog)  
**UART:** 115200, 8N1 (LSB first), sin paridad — **EoS:** `\n` (LF, 0x0A)  
**Reloj RTL:** 50 MHz *(en simulación puede usarse un clock reducido para acelerar, manteniendo el comportamiento)*

> **Cómo leer esta tabla:**  
> - **Caso**: estímulo aplicado en el testbench.  
> - **Esperado**: comportamiento requerido por el enunciado.  
> - **Evidencia**: captura (en `docs/`) y/o logs en consola.

---

## 1) Pruebas de UART + Tick (Base de la comunicación)

| ID | Caso (estímulo) | Esperado | Evidencia |
|---:|---|---|---|
| UART-01 | Generación de `tick` a tasa de baud (con `CLOCK_HZ/BAUD`) | `tick` es pulso de 1 ciclo, periódico, estable | `docs/wave_baud.png` |
| UART-02 | Trama válida UART: start=0, 8 bits, stop=1 | `rx_valid=1` exactamente 1 vez por byte, `rx_data` correcto | `docs/wave_rx_buffer.png` |
| UART-03 | Start glitch corto (0 muy breve y regreso a 1) | No debe considerarse inicio válido (no genera byte / no altera eos) | `docs/wave_rx_buffer.png` + logs (si aplica) |
| UART-04 | Stop bit inválido (stop≠1) | Byte descartado: `rx_valid` NO se activa | `docs/wave_rx_buffer.png` (si se incluyó) |

---

## 2) Pruebas de Buffer RX (32 bytes) + `eos_flag`

| ID | Caso (estímulo) | Esperado | Evidencia |
|---:|---|---|---|
| BUF-01 | Enviar `HELP\n` | Bytes almacenados hasta `\n`, `last_len=4`, `eos_flag=1` | `docs/wave_rx_buffer.png` |
| BUF-02 | Tras `\n`, se reinicia puntero | `wr_ptr` vuelve a 0 inmediatamente al recibir `\n` | `docs/wave_rx_buffer.png` |
| BUF-03 | `eos_flag` permanece activo | `eos_flag=1` se mantiene hasta detectar un nuevo **start bit** | `docs/wave_rx_buffer.png` |
| BUF-04 | Overflow: enviar >32 bytes sin `\n` | `full=1`, el buffer entra en **stall**: no guarda más bytes | `docs/wave_rx_buffer.png` |
| BUF-05 | Recovery post-overflow: luego llega `\n` | Se marca `eos_flag`, se captura `last_len`, se reinicia puntero | `docs/wave_rx_buffer.png` |

---

## 3) Pruebas del Parser (Comandos HMI)

| ID | Caso (estímulo) | Esperado | Evidencia |
|---:|---|---|---|
| PAR-01 | `HELP\n` | `cmd_valid` (1 ciclo), `cmd_type=HELP` | `docs/wave_top_pwm.png` |
| PAR-02 | `STATUS\n` | `cmd_valid` (1 ciclo), `cmd_type=STATUS` | `docs/wave_top_pwm.png` |
| PAR-03 | `DC50\n` | `cmd_valid`, `cmd_type=DC`, `cmd_param=50` | `docs/wave_top_pwm.png` |
| PAR-04 | `POW23\n` | `cmd_valid`, `cmd_type=POW2`, `cmd_param=3` | `docs/wave_top_pwm.png` |
| PAR-05 | `POW59\n` (inválido) | `cmd_valid`, comando reconocido pero parámetro inválido → no update | `docs/wave_top_pwm.png` |
| PAR-06 | `XYZ\n` (desconocido) | `cmd_valid`, `cmd_type=UNKNOWN` | `docs/wave_top_pwm.png` |

---

## 4) Pruebas de TX (Respuestas HMI por UART)

| ID | Caso (estímulo) | Esperado | Evidencia |
|---:|---|---|---|
| TX-01 | `HELP\n` | Se transmite mensaje de ayuda por `uart_tx_line` | `docs/wave_uart_tx.png` + `docs/wave_top_pwm.png` |
| TX-02 | `STATUS\n` | Se transmite `F=xxxxxHz DC=yy%\n` | `docs/wave_uart_tx.png` + `docs/wave_top_pwm.png` |
| TX-03 | `DC50\n` (válido) | Se transmite `OK\n` | `docs/wave_uart_tx.png` |
| TX-04 | `POW59\n` (inválido) | Se transmite `FAIL\n` | `docs/wave_uart_tx.png` |
| TX-05 | `XYZ\n` (desconocido) | Se transmite `FAIL\n` | `docs/wave_uart_tx.png` |

> Nota: En ondas se recomienda mostrar `tx_ready`, `tx_valid`, `tx_data` y `uart_tx_line` para evidenciar el handshake y el framing.

---

## 5) Pruebas de PWM (Frecuencia, Duty y Pulso Centrado)

| ID | Caso (estímulo) | Esperado | Evidencia |
|---:|---|---|---|
| PWM-01 | Estado tras reset | Duty y divisores en valores por defecto (ej. duty=50%) | `docs/wave_top_pwm.png` + `docs/wave_pwm.png` |
| PWM-02 | `DC50\n` | Duty cambia a 50% (actualiza `duty_reg`) | `docs/wave_pwm.png` |
| PWM-03 | `DC99\n` | Duty cercano al máximo permitido (99%) | `docs/wave_pwm.png` *(si se incluyó)* |
| PWM-04 | Duty inválido (>=100) | No cambia `duty_reg`, se responde FAIL | `docs/wave_top_pwm.png` + `docs/wave_uart_tx.png` *(si se incluyó)* |
| PWM-05 | `POW23\n` | Cambia frecuencia según `fPWM = 50kHz / (2^POW2 * 5^POW5)` | `docs/wave_pwm.png` + `docs/wave_top_pwm.png` |
| PWM-06 | Pulso centrado | El HIGH ocurre en el centro del período (center-aligned) | `docs/wave_pwm.png` |

---

## 6) Pruebas End-to-End (UART→RX→Buffer→Parser→Regs→PWM→TX)

| ID | Caso (secuencia) | Esperado | Evidencia |
|---:|---|---|---|
| E2E-01 | `HELP\n` → `STATUS\n` | Se procesan ambas cadenas, TX emite HELP y STATUS | `docs/wave_top_pwm.png` + `docs/wave_uart_tx.png` |
| E2E-02 | `DC50\n` → `STATUS\n` | Duty actualiza y STATUS refleja el nuevo operating point | `docs/wave_top_pwm.png` |
| E2E-03 | `POW23\n` → `STATUS\n` | Frecuencia actualiza y STATUS refleja nueva frecuencia | `docs/wave_top_pwm.png` |
| E2E-04 | Overflow + `\n` + comando válido | Buffer se llena (stall), luego recovery con `\n`, y el sistema vuelve a aceptar comandos | `docs/wave_rx_buffer.png` + `docs/wave_top_pwm.png` |

---

## 7) Checklist final vs. requisitos del enunciado

- [x] `tick` desde 50 MHz para 115200 bps  
- [x] UART 8N1 (start, 8 bits LSB first, stop) + spacing entre bytes  
- [x] Buffer RX 32 bytes con stall + reset pointer en EoS + `eos_flag` hasta nuevo start  
- [x] Parser con comandos HELP / STATUS / DC## / POW2# / POW5# + FAIL para desconocidos  
- [x] Manejo de inválidos sin actualizar registros + respuesta FAIL  
- [x] PWM centrado dentro del período y reconfigurable en runtime  
- [x] Evidencia por ondas y logs

---
