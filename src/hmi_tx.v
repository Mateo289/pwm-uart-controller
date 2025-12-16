`timescale 1ns/1ps
// hmi_tx.v
// Manejador TX de mensajes (HELP/STATUS/OK/FAIL). Produce bytes hacia uart_tx.
module hmi_tx(
  input  wire clk,
  input  wire arst_n,
  input  wire tick,

  // request
  input  wire send_help,
  input  wire send_status,
  input  wire send_ok,
  input  wire send_fail,

  input  wire [31:0] freq_hz,
  input  wire [6:0]  duty,

  // hacia uart_tx
  input  wire tx_ready,
  output reg  tx_valid,
  output reg  [7:0] tx_data,

  output reg  busy
);

  // pequeño generador de ascii para 5 dígitos (0..50000)
  function automatic [7:0] ascii_digit(input integer v);
    ascii_digit = "0" + v[7:0];
  endfunction

  function automatic [39:0] u16_to_5ascii(input integer val);
    integer d0,d1,d2,d3,d4;
    integer x;
    begin
      x = val;
      if (x < 0) x = 0;
      if (x > 99999) x = 99999;
      d4 = x / 10000; x = x % 10000;
      d3 = x / 1000;  x = x % 1000;
      d2 = x / 100;   x = x % 100;
      d1 = x / 10;    x = x % 10;
      d0 = x;
      u16_to_5ascii = {ascii_digit(d4), ascii_digit(d3), ascii_digit(d2), ascii_digit(d1), ascii_digit(d0)};
    end
  endfunction

  function automatic [15:0] u8_to_2ascii(input integer val);
    integer d1,d0;
    integer x;
    begin
      x = val;
      if (x < 0) x = 0;
      if (x > 99) x = 99;
      d1 = x/10;
      d0 = x%10;
      u8_to_2ascii = {ascii_digit(d1), ascii_digit(d0)};
    end
  endfunction

  localparam S_IDLE = 3'd0;
  localparam S_SEND = 3'd1;

  reg [2:0] state;
  reg [7:0] msg [0:127];
  reg [7:0] msg_len;
  reg [7:0] idx;

  task automatic load_ok;
    begin
      msg_len = 3;
      msg[0] = "O"; msg[1] = "K"; msg[2] = 8'h0A;
    end
  endtask

  task automatic load_fail;
    begin
      msg_len = 5;
      msg[0] = "F"; msg[1] = "A"; msg[2] = "I"; msg[3] = "L"; msg[4] = 8'h0A;
    end
  endtask

  task automatic load_help;
    begin
      // ayuda concisa pero clara
      // "HELP, STATUS, DC##, POW2#, POW5#\n"
      msg_len = 33;
      msg[0]="H";msg[1]="E";msg[2]="L";msg[3]="P";msg[4]=":";
      msg[5]=" ";msg[6]="S";msg[7]="T";msg[8]="A";msg[9]="T";msg[10]="U";msg[11]="S";
      msg[12]=",";msg[13]=" ";msg[14]="D";msg[15]="C";msg[16]="#";msg[17]="#";
      msg[18]=",";msg[19]=" ";msg[20]="P";msg[21]="O";msg[22]="W";msg[23]="2";msg[24]="#";
      msg[25]=",";msg[26]=" ";msg[27]="P";msg[28]="O";msg[29]="W";msg[30]="5";msg[31]="#";
      msg[32]=8'h0A;
    end
  endtask

  task automatic load_status;
    reg [39:0] f5;
    reg [15:0] d2;
    begin
      // "F=xxxxxHz DC=yy%\n" => len=17
      f5 = u16_to_5ascii(freq_hz);
      d2 = u8_to_2ascii(duty);

      msg_len = 17;
      msg[0]="F"; msg[1]="=";
      msg[2]=f5[39:32]; msg[3]=f5[31:24]; msg[4]=f5[23:16]; msg[5]=f5[15:8]; msg[6]=f5[7:0];
      msg[7]="H"; msg[8]="z"; msg[9]=" "; msg[10]="D"; msg[11]="C"; msg[12]="=";
      msg[13]=d2[15:8]; msg[14]=d2[7:0];
      msg[15]="%"; msg[16]=8'h0A;
    end
  endtask

  // selector con prioridad (para no chocar)
  wire req_any = send_help | send_status | send_ok | send_fail;

  always @(posedge clk or negedge arst_n) begin
    if (!arst_n) begin
      state   <= S_IDLE;
      tx_valid<= 1'b0;
      tx_data <= 8'h00;
      busy    <= 1'b0;
      msg_len <= 0;
      idx     <= 0;
    end else begin
      tx_valid <= 1'b0;

      case (state)
        S_IDLE: begin
          busy <= 1'b0;
          if (req_any) begin
            // cargar mensaje
            if (send_help)      load_help();
            else if (send_status) load_status();
            else if (send_ok)     load_ok();
            else                  load_fail();

            idx   <= 0;
            busy  <= 1'b1;
            state <= S_SEND;
          end
        end

        S_SEND: begin
          busy <= 1'b1;
          if (tx_ready && tick) begin
            tx_data  <= msg[idx];
            tx_valid <= 1'b1;
            if (idx == msg_len-1) begin
              state <= S_IDLE;
            end else idx <= idx + 1;
          end
        end

        default: state <= S_IDLE;
      endcase
    end
  end

endmodule
