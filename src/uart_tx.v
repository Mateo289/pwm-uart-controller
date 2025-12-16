`timescale 1ns/1ps
// uart_tx.v
// UART TX 8N1 con tick externo.
// Interfaz: tx_valid/tx_data cuando tx_ready=1
module uart_tx(
  input  wire clk,
  input  wire arst_n,
  input  wire tick,
  input  wire [7:0] tx_data,
  input  wire tx_valid,
  output reg  tx_ready,
  output reg  tx_line
);
  localparam IDLE  = 2'd0;
  localparam START = 2'd1;
  localparam DATA  = 2'd2;
  localparam STOP  = 2'd3;

  reg [1:0] state;
  reg [2:0] bit_idx;
  reg [7:0] shreg;

  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      state    <= IDLE;
      bit_idx  <= 3'd0;
      shreg    <= 8'h00;
      tx_ready <= 1'b1;
      tx_line  <= 1'b1;
    end else begin
      case (state)
        IDLE: begin
          tx_line  <= 1'b1;
          tx_ready <= 1'b1;
          if (tx_valid) begin
            shreg    <= tx_data;
            tx_ready <= 1'b0;
            state    <= START;
          end
        end

        START: if (tick) begin
          tx_line <= 1'b0;
          state   <= DATA;
          bit_idx <= 3'd0;
        end

        DATA: if (tick) begin
          tx_line <= shreg[0];
          shreg   <= {1'b0, shreg[7:1]};
          if (bit_idx == 3'd7) state <= STOP;
          else bit_idx <= bit_idx + 3'd1;
        end

        STOP: if (tick) begin
          tx_line <= 1'b1;
          state   <= IDLE;
        end

        default: state <= IDLE;
      endcase
    end
  end
endmodule
