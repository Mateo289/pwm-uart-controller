`timescale 1ns/1ps
module top #(
  parameter integer CLOCK_HZ = 50_000_000,
  parameter integer BAUD     = 115200,
  parameter [7:0]   END_CHAR = 8'h0A
)(
  input  wire clk,
  input  wire arst_n,
  input  wire uart_rx_line,
  output wire uart_tx_line,
  output wire pwm_out
);

  wire tick;
  baud_tick #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD)) u_tick(
    .clk(clk), .arst_n(arst_n), .tick(tick)
  );

  wire [7:0] rx_data;
  wire rx_valid, start_seen;
  uart_rx u_rx(
    .clk(clk), .arst_n(arst_n), .tick(tick),
    .rx(uart_rx_line),
    .rx_data(rx_data), .rx_valid(rx_valid),
    .start_seen(start_seen)
  );

  wire [7:0] mem [0:31];
  wire [5:0] wr_ptr;
  wire full;
  wire eos_flag;
  wire [5:0] last_len;

  rx_buffer_32 #(.END_CHAR(END_CHAR)) u_buf(
    .clk(clk), .arst_n(arst_n),
    .start_seen(start_seen),
    .rx_valid(rx_valid), .rx_data(rx_data),
    .mem(mem), .wr_ptr(wr_ptr),
    .full(full),
    .eos_flag(eos_flag),
    .last_len(last_len)
  );

  wire cmd_valid;
  wire [2:0] cmd_type;
  wire [7:0] cmd_param;

  cmd_parser u_parser(
    .clk(clk), .arst_n(arst_n),
    .eos_flag(eos_flag),
    .last_len(last_len),
    .mem(mem),
    .cmd_valid(cmd_valid),
    .cmd_type(cmd_type),
    .cmd_param(cmd_param)
  );

  // Registros de configuración
  reg [1:0] pow2_reg, pow5_reg;
  reg [6:0] duty_reg;

  // PWM
  wire [31:0] period_ticks;
  wire [31:0] freq_hz;

  pwm_core #(.CLOCK_HZ(CLOCK_HZ)) u_pwm(
    .clk(clk), .arst_n(arst_n),
    .pow2(pow2_reg), .pow5(pow5_reg),
    .duty(duty_reg),
    .pwm_out(pwm_out),
    .period_ticks(period_ticks),
    .freq_hz(freq_hz)
  );

  // TX
  wire tx_ready;
  reg send_help, send_status, send_ok, send_fail;

  uart_tx u_tx(
    .clk(clk), .arst_n(arst_n), .tick(tick),
    .tx_data(tx_data), .tx_valid(tx_valid),
    .tx_ready(tx_ready),
    .tx_line(uart_tx_line)
  );

  wire tx_valid;
  wire [7:0] tx_data;
  wire hmi_busy;

  hmi_tx u_hmi(
    .clk(clk), .arst_n(arst_n), .tick(tick),
    .send_help(send_help),
    .send_status(send_status),
    .send_ok(send_ok),
    .send_fail(send_fail),
    .freq_hz(freq_hz),
    .duty(duty_reg),
    .tx_ready(tx_ready),
    .tx_valid(tx_valid),
    .tx_data(tx_data),
    .busy(hmi_busy)
  );

  // lógica de control de comandos (latencia 1 evento)
  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      pow2_reg <= 2'd0;
      pow5_reg <= 2'd0;
      duty_reg <= 7'd50; // valor reset razonable
      send_help   <= 1'b0;
      send_status <= 1'b0;
      send_ok     <= 1'b0;
      send_fail   <= 1'b0;
    end else begin
      // defaults (pulsos)
      send_help   <= 1'b0;
      send_status <= 1'b0;
      send_ok     <= 1'b0;
      send_fail   <= 1'b0;

      if (cmd_valid && !hmi_busy) begin
        case (cmd_type)
          3'd1: begin // HELP
            send_help <= 1'b1;
          end

          3'd2: begin // STATUS
            send_status <= 1'b1;
          end

          3'd3: begin // DC##
            if (cmd_param <= 8'd99) begin
              duty_reg <= cmd_param[6:0];
              send_ok  <= 1'b1;
            end else begin
              send_fail <= 1'b1;
            end
          end

          3'd4: begin // POW2#
            if (cmd_param <= 8'd3) begin
              pow2_reg <= cmd_param[1:0];
              send_ok  <= 1'b1;
            end else begin
              send_fail <= 1'b1;
            end
          end

          3'd5: begin // POW5#
            if (cmd_param <= 8'd3) begin
              pow5_reg <= cmd_param[1:0];
              send_ok  <= 1'b1;
            end else begin
              send_fail <= 1'b1;
            end
          end

          default: begin
            send_fail <= 1'b1;
          end
        endcase
      end
    end
  end

endmodule
