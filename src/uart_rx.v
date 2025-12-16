`timescale 1ns/1ps
// uart_rx.v
// UART RX 8N1 con tick externo. Sincroniza rx al clk para robustez.
// - start_seen: pulso al detectar flanco 1->0 (nuevo start)
// - rx_valid: pulso 1 ciclo cuando byte válido recibido
module uart_rx(
  input  wire clk,
  input  wire arst_n,
  input  wire tick,
  input  wire rx,
  output reg  [7:0] rx_data,
  output reg  rx_valid,
  output reg  start_seen
);
  // sync rx
  reg rx_s, rx_s_d;
  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      rx_s   <= 1'b1;
      rx_s_d <= 1'b1;
    end else begin
      rx_s_d <= rx_s;
      rx_s   <= rx;
    end
  end
  wire start_edge = (rx_s_d==1'b1) && (rx_s==1'b0);

  localparam IDLE      = 2'd0;
  localparam START_CHK = 2'd1;
  localparam DATA      = 2'd2;
  localparam STOP      = 2'd3;

  reg [1:0] state;
  reg [2:0] bit_idx;
  reg [7:0] shreg;

  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      state      <= IDLE;
      bit_idx    <= 3'd0;
      shreg      <= 8'h00;
      rx_data    <= 8'h00;
      rx_valid   <= 1'b0;
      start_seen <= 1'b0;
    end else begin
      rx_valid   <= 1'b0;
      start_seen <= 1'b0;

      case (state)
        IDLE: begin
          if (start_edge) begin
            start_seen <= 1'b1;
            state      <= START_CHK;
            bit_idx    <= 3'd0;
          end
        end

        START_CHK: begin
          if (tick) begin
            if (rx_s == 1'b0) state <= DATA; // start confirmado
            else state <= IDLE;              // glitch
          end
        end

        DATA: begin
          if (tick) begin
            // LSB first
            shreg <= {rx_s, shreg[7:1]};
            if (bit_idx == 3'd7) begin
              state   <= STOP;
              bit_idx <= 3'd0;
            end else bit_idx <= bit_idx + 3'd1;
          end
        end

        STOP: begin
          if (tick) begin
            if (rx_s == 1'b1) begin
              rx_data  <= shreg;
              rx_valid <= 1'b1;
            end
            state <= IDLE;
          end
        end

        default: state <= IDLE;
      endcase
    end
  end
endmodule
