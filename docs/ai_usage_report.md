# Reporte de uso de IA — Transparencia y evaluación crítica

## 1) Herramienta de IA utilizada
Se utilizó **ChatGPT (OpenAI)** como asistente para:
- Definir arquitectura modular del sistema
- Proponer partición RTL y estrategia de verificación
- Generar plantillas de módulos y testbenches
- Revisar coherencia con los requisitos del enunciado

## 2) Estrategia de prompts (cómo se estructuraron)
Se siguió una estrategia iterativa:

1. **Prompts de requisitos**: primero se entregó el texto del enunciado y se pidió “descomponer en módulos” y “listar señales”.
2. **Prompts de diseño**: se solicitó “módulos sintetizables” con interfaces claras y comentarios.
3. **Prompts de verificación**: se pidió “testbench bit-level UART” y “casos dirigidos + overflow + inválidos”.
4. **Prompts de depuración**: cuando aparecieron errores (por ejemplo, módulos faltantes o mismatch), se pegó el log exacto y se pidió corrección manteniendo el estilo del proyecto.

## 3) Extracto de interacción (ejemplos)
### Prompt 1 (arquitectura)
**Usuario:** “Planea la entrega paso a paso y define módulos UART RX/TX, buffer 32, parser, PWM centrado.”  
**IA:** propuso partición por módulos, señal `tick`, buffer con `eos_flag`, y separación de HMI TX.

### Prompt 2 (verificación a nivel de bit)
**Usuario:** “Dame un TB que modele start/stop, LSB first, y spacing entre bytes, con autocheck.”  
**IA:** entregó tareas `uart_send_byte` y secuencias dirigidas para HELP/STATUS/DC/POW2/POW5, inválidos y overflow.

### Prompt 3 (depuración)  
**IA:** identificó causa (por ejemplo, “Unknown module type” por no incluir módulos dependientes en `design.sv`) y ajustó el flujo para EDA Playground.

> (Opcional) Pega capturas o fragmentos de chat reales aquí para reforzar transparencia.

## 4) Qué se aceptó, qué se modificó y qué se rechazó
- **Aceptado**:
  - Partición modular (tick/RX/buffer/parser/PWM/HMI/TX)
  - Enfoque de verificación bit-level UART
  - Política “no update” ante parámetros inválidos
- **Modificado**:
  - Frecuencias de simulación para acelerar (CLOCK_HZ y BAUD reducidos en TB)
  - Mensajes de HELP/STATUS para mantenerlos concisos y consistentes
- **Rechazado**:
  - Soluciones que no respetaban el comportamiento de `eos_flag` (activo hasta nuevo start)
  - Testbenches que no modelaban spacing o framing real

## 5) Reflexión crítica
La IA ayudó a:
- Reducir el tiempo de armado de la infraestructura (módulos + TB)
- Mantener coherencia entre requisitos y diseño

Limitaciones:
- Fue necesario revisar cuidadosamente detalles del protocolo UART (LSB first, stop bit) y del buffer (stall/full), porque pequeños errores de interpretación pueden romper pruebas o requisitos.

En conclusión, la IA se usó como apoyo, pero la validación final se realizó mediante:
- Revisión del RTL contra los requisitos
- Simulación dirigida y evidencia en ondas
- Comprobación del comportamiento ante casos límite (inválidos y overflow)

---
