`timescale 1ns/1ps
// cmd_parser.v
// Cuando eos_flag sube, analiza mem[0:last_len-1] y produce cmd_valid (1 ciclo).
module cmd_parser(
  input  wire clk,
  input  wire arst_n,
  input  wire eos_flag,
  input  wire [5:0] last_len,
  input  wire [7:0] mem [0:31],

  output reg  cmd_valid,
  output reg  [2:0] cmd_type,      // 0=UNK,1=HELP,2=STATUS,3=DC,4=POW2,5=POW5
  output reg  [7:0] cmd_param       // para DC: 0..255 (usamos 0..99); pow2/pow5: 0..9
);

  reg eos_d;
  wire eos_rise = eos_flag & ~eos_d;

  function automatic bit is_digit(input [7:0] c);
    is_digit = (c >= "0") && (c <= "9");
  endfunction

  function automatic [7:0] to_digit(input [7:0] c);
    to_digit = c - "0";
  endfunction

  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      eos_d     <= 1'b0;
      cmd_valid <= 1'b0;
      cmd_type  <= 3'd0;
      cmd_param <= 8'd0;
    end else begin
      eos_d     <= eos_flag;
      cmd_valid <= 1'b0;

      if (eos_rise) begin
        cmd_type  <= 3'd0;
        cmd_param <= 8'd0;

        // HELP
        if (last_len == 6'd4 &&
            mem[0]=="H" && mem[1]=="E" && mem[2]=="L" && mem[3]=="P") begin
          cmd_type  <= 3'd1;
          cmd_valid <= 1'b1;

        // STATUS
        end else if (last_len == 6'd6 &&
            mem[0]=="S" && mem[1]=="T" && mem[2]=="A" && mem[3]=="T" && mem[4]=="U" && mem[5]=="S") begin
          cmd_type  <= 3'd2;
          cmd_valid <= 1'b1;

        // DC##
        end else if (last_len == 6'd4 &&
            mem[0]=="D" && mem[1]=="C" &&
            is_digit(mem[2]) && is_digit(mem[3])) begin
          cmd_type  <= 3'd3;
          cmd_param <= (to_digit(mem[2]) * 8'd10) + to_digit(mem[3]);
          cmd_valid <= 1'b1;

        // POW2#
        end else if (last_len == 6'd5 &&
            mem[0]=="P" && mem[1]=="O" && mem[2]=="W" && mem[3]=="2" &&
            is_digit(mem[4])) begin
          cmd_type  <= 3'd4;
          cmd_param <= to_digit(mem[4]);
          cmd_valid <= 1'b1;

        // POW5#
        end else if (last_len == 6'd5 &&
            mem[0]=="P" && mem[1]=="O" && mem[2]=="W" && mem[3]=="5" &&
            is_digit(mem[4])) begin
          cmd_type  <= 3'd5;
          cmd_param <= to_digit(mem[4]);
          cmd_valid <= 1'b1;

        end else begin
          cmd_type  <= 3'd0;
          cmd_param <= 8'd0;
          cmd_valid <= 1'b1; // unknown también produce evento (para responder FAIL)
        end
      end
    end
  end
endmodule
