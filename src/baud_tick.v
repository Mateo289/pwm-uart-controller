`timescale 1ns/1ps
// baud_tick.v
// Pulso tick de 1 ciclo cada DIV ciclos: DIV = CLOCK_HZ/BAUD
module baud_tick #(
  parameter integer CLOCK_HZ = 50_000_000,
  parameter integer BAUD     = 115200
)(
  input  wire clk,
  input  wire arst_n,
  output reg  tick
);
  localparam integer DIV = (CLOCK_HZ + (BAUD/2)) / BAUD;
  integer cnt;

  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      cnt  <= 0;
      tick <= 1'b0;
    end else begin
      if (DIV <= 1) begin
        tick <= 1'b1;
        cnt  <= 0;
      end else if (cnt == DIV-1) begin
        cnt  <= 0;
        tick <= 1'b1;
      end else begin
        cnt  <= cnt + 1;
        tick <= 1'b0;
      end
    end
  end
endmodule
