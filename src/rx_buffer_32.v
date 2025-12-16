`timescale 1ns/1ps
// rx_buffer_32.v
// Buffer RX 32 bytes con stall.
// - ptr se resetea al recibir END_CHAR
// - eos_flag se setea con END_CHAR y se mantiene hasta start_seen
// - last_len se captura al recibir END_CHAR
module rx_buffer_32 #(
  parameter [7:0] END_CHAR = 8'h0A // '\n'
)(
  input  wire clk,
  input  wire arst_n,

  input  wire start_seen,
  input  wire rx_valid,
  input  wire [7:0] rx_data,

  output reg  [7:0] mem [0:31],
  output reg  [5:0] wr_ptr,
  output wire full,

  output reg  eos_flag,
  output reg  [5:0] last_len
);
  assign full = (wr_ptr >= 32);

  integer i;
  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      wr_ptr   <= 0;
      eos_flag <= 1'b0;
      last_len <= 0;
      for (i=0; i<32; i=i+1) mem[i] <= 8'h00;
    end else begin
      if (start_seen) eos_flag <= 1'b0;

      if (rx_valid) begin
        if (rx_data == END_CHAR) begin
          eos_flag <= 1'b1;
          last_len <= wr_ptr; // longitud antes del reset
          wr_ptr   <= 0;
        end else begin
          if (!full) begin
            mem[wr_ptr] <= rx_data;
            wr_ptr      <= wr_ptr + 1;
          end
          // si full: stall
        end
      end
    end
  end
endmodule
