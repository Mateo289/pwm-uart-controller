`timescale 1ns/1ps
// pwm_core.v
// PWM centrado con clk=50MHz. fPWM = 50kHz / (2^pow2 * 5^pow5)
// duty: 0..99 (porcentaje)
module pwm_core #(
  parameter integer CLOCK_HZ = 50_000_000
)(
  input  wire clk,
  input  wire arst_n,
  input  wire [1:0] pow2,
  input  wire [1:0] pow5,
  input  wire [6:0] duty,   // 0..99
  output reg  pwm_out,
  output reg  [31:0] period_ticks,
  output reg  [31:0] freq_hz
);
  // base: 50kHz => period_base = 50MHz/50k = 1000
  localparam integer BASE_PWM_HZ = 50_000;
  localparam integer PERIOD_BASE = CLOCK_HZ / BASE_PWM_HZ; // 1000

  function automatic [31:0] pow2_val(input [1:0] p);
    case (p)
      2'd0: pow2_val = 32'd1;
      2'd1: pow2_val = 32'd2;
      2'd2: pow2_val = 32'd4;
      default: pow2_val = 32'd8;
    endcase
  endfunction

  function automatic [31:0] pow5_val(input [1:0] p);
    case (p)
      2'd0: pow5_val = 32'd1;
      2'd1: pow5_val = 32'd5;
      2'd2: pow5_val = 32'd25;
      default: pow5_val = 32'd125;
    endcase
  endfunction

  reg [31:0] phase;
  reg [31:0] high_ticks;
  reg [31:0] on_start;
  reg [31:0] on_end;

  always @(*) begin
    period_ticks = PERIOD_BASE * pow2_val(pow2) * pow5_val(pow5);
    if (period_ticks == 0) period_ticks = 1;
    // freq = 50MHz / period_ticks
    freq_hz = CLOCK_HZ / period_ticks;

    // high_ticks = round(period*duty/100) (aquí truncado, suficiente)
    high_ticks = (period_ticks * duty) / 100;

    // centrar pulso
    if (high_ticks > period_ticks) high_ticks = period_ticks;
    on_start = (period_ticks - high_ticks) / 2;
    on_end   = on_start + high_ticks;
  end

  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      phase   <= 0;
      pwm_out <= 1'b0;
    end else begin
      if (phase == period_ticks-1) phase <= 0;
      else phase <= phase + 1;

      if (high_ticks == 0) pwm_out <= 1'b0;
      else if (phase >= on_start && phase < on_end) pwm_out <= 1'b1;
      else pwm_out <= 1'b0;
    end
  end

endmodule
