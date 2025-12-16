# Generador PWM controlado vía UART (Verilog) — 8N1 @ 115200

**Curso:** Diseño y Verificación de Sistemas Digitales (2025-2S)  
**Entrega:** Third assignment — sequential and combinational design  
**Estudiante:** Mateo Duque Gaviria
**Reloj del sistema (RTL):** 50 MHz  
**UART:** 115200 baudios, 8 bits de datos (LSB first), 1 start, 1 stop, sin paridad  
**Fin de cadena (EoS):** LF `\n` (0x0A)

---

## 1. Resumen del proyecto

Este proyecto implementa un **sistema digital de control** que permite **modificar en tiempo de ejecución** la **frecuencia** y el **ciclo de trabajo** de una señal **PWM**, usando comandos recibidos por **UART**. El diseño se construye en **módulos RTL** con interfaces claras y se acompaña de un esquema de verificación basado en **estimulación UART a nivel de bit** (start/stop + spacing entre bytes), comprobación automática y evidencia en formas de onda.

Características principales:

- **Frecuencia PWM**:
  \[
  f_{PWM}=\frac{50\,kHz}{(2^{POW2})\cdot(5^{POW5})},
  \quad POW2,POW5\in\{0,1,2,3\}
  \]
  - Frecuencia máxima: 50 kHz (POW2=0, POW5=0)
  - Frecuencia mínima: 50 Hz (POW2=3, POW5=3)

- **Duty cycle** en pasos de 1%: valores válidos 0% a 99%.  
  Valores mayores a 99 se consideran inválidos y no aplican cambios.

- **PWM centrado**: el pulso se ubica en el centro del período.

- **Buffer RX de 32 bytes**:
  - Se detiene (stall) cuando está lleno.
  - El puntero se reinicia cuando se recibe el carácter de fin de cadena (`\n`).
  - Se activa un `eos_flag` al recibir `\n`, y se mantiene hasta que se detecta un nuevo **start bit**.

- **Robustez**:
  - Rechazo de start glitch (confirmación del start en el siguiente tick).
  - Validación del stop bit (si no llega stop=1, se descarta la trama).

---

## 2. Comandos soportados (HMI)

El sistema interpreta comandos ASCII terminados en `\n`:

| Comando | Descripción | Respuesta |
|---|---|---|
| `HELP\n` | Envía la ayuda | Mensaje HELP |
| `STATUS\n` | Reporta frecuencia y duty actuales | `F=xxxxxHz DC=yy%\n` |
| `DC##\n` | Ajusta duty (00–99) | `OK\n` si válido, `FAIL\n` si inválido |
| `POW2#\n` | Ajusta exponente base-2 (0–3) | `OK\n` o `FAIL\n` |
| `POW5#\n` | Ajusta exponente base-5 (0–3) | `OK\n` o `FAIL\n` |
| (otro) | Comando desconocido | `FAIL\n` |

Notas:
- Si el parámetro es inválido, el registro NO cambia (política “no update”).
- Comandos con formato/longitud incorrecta se tratan como desconocidos.

---

## 3. Arquitectura (diagrama de bloques)

El diagrama de bloques se encuentra en:

- `docs/block_diagram.png`

Módulos principales:
- `baud_tick.v`: genera `tick` para muestreo/transmisión UART.
- `uart_rx.v`: recibe bytes UART 8N1 con confirmación de start y validación de stop.
- `rx_buffer_32.v`: buffer de 32 bytes con stall + `eos_flag` + `last_len`.
- `cmd_parser.v`: decodifica HELP/STATUS/DC##/POW2#/POW5# a partir del string recibido.
- `pwm_core.v`: PWM centrado con escalamiento por POW2/POW5 y duty 0..99.
- `hmi_tx.v` + `uart_tx.v`: formatea y envía respuestas por UART.
- `top.v`: integración y registros de configuración.

---

## 4. Evidencia de simulación (capturas)

Se incluyen capturas de formas de onda en `docs/`:

- `docs/wave_baud.png` (tick del generador de baudios)
- `docs/wave_rx_buffer.png` (RX + buffer + eos_flag + overflow)
- `docs/wave_uart_tx.png` (TX + bytes enviados y línea UART_TX)
- `docs/wave_top_pwm.png` (integración total + PWM + comandos)

En las ondas se evidencia:
- Tramas UART completas (start/data/stop)
- Recepción correcta de comandos y activación de `cmd_valid`
- Respuestas por TX (OK/FAIL/HELP/STATUS)
- PWM centrado y cambio de configuración tras comandos válidos
- Comportamiento del buffer ante overflow y `eos_flag`

---

## 5. Cómo correr en local (Icarus Verilog)

Desde la raíz del proyecto (si el docente desea ejecutarlo):

```bash
iverilog -g2012 -Wall -o sim \
  src/baud_tick.v src/uart_rx.v src/uart_tx.v src/rx_buffer_32.v \
  src/cmd_parser.v src/pwm_core.v src/hmi_tx.v src/top.v \
  tb/tb_top.v
vvp sim
