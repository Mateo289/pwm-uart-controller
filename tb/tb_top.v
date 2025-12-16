`timescale 1ns/1ps
module tb_top;

  reg clk, arst_n;
  reg uart_rx_line;
  wire uart_tx_line;
  wire pwm_out;

  // Para sim rápida (no 50MHz real): bajamos clock y subimos baud relativo
  localparam integer CLOCK_HZ = 1_000_000;
  localparam integer BAUD     = 10_000;
  localparam integer DIV      = (CLOCK_HZ + (BAUD/2)) / BAUD;

  top #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD), .END_CHAR(8'h0A)) dut (
    .clk(clk), .arst_n(arst_n),
    .uart_rx_line(uart_rx_line),
    .uart_tx_line(uart_tx_line),
    .pwm_out(pwm_out)
  );

  // Monitor del TX: decodificamos la salida con otro uart_rx
  wire tick_mon;
  baud_tick #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD)) u_tick_mon(
    .clk(clk), .arst_n(arst_n), .tick(tick_mon)
  );

  wire [7:0] tx_byte;
  wire tx_valid;
  wire tx_start_seen;
  uart_rx u_tx_mon(
    .clk(clk), .arst_n(arst_n), .tick(tick_mon),
    .rx(uart_tx_line),
    .rx_data(tx_byte), .rx_valid(tx_valid),
    .start_seen(tx_start_seen)
  );

  initial clk=0;
  always #5 clk=~clk;

  initial begin
    $dumpfile("wave.vcd");
    $dumpvars(0, tb_top);
  end

  `include "uart_tasks.svh"

  // Captura de strings enviados por TX
  reg [7:0] tx_log [0:255];
  integer tx_len;

  task automatic tx_log_clear;
    integer i;
    begin
      tx_len = 0;
      for (i=0;i<256;i=i+1) tx_log[i]=8'h00;
    end
  endtask

  task automatic tx_log_collect(input integer max_bytes);
    integer tmo;
    begin
      tmo = 0;
      while (tx_len < max_bytes && tmo < 200000) begin
        @(posedge clk);
        if (tx_valid) begin
          tx_log[tx_len] = tx_byte;
          tx_len = tx_len + 1;
        end
        tmo = tmo + 1;
      end
    end
  endtask

  function automatic bit ends_with_lf;
    begin
      ends_with_lf = (tx_len>0 && tx_log[tx_len-1]==8'h0A);
    end
  endfunction

  task automatic expect_string(input string s);
    integer i;
    begin
      if (tx_len != s.len()) begin
        $display("ERROR: len esperado=%0d obtenido=%0d", s.len(), tx_len);
        $fatal;
      end
      for (i=0;i<s.len();i=i+1) begin
        if (tx_log[i] !== s[i]) begin
          $display("ERROR: mismatch en i=%0d exp=%0h got=%0h", i, s[i], tx_log[i]);
          $fatal;
        end
      end
      $display("OK: TX = \"%s\"", s);
    end
  endtask

  // Medición aproximada de duty sobre un periodo (para evidencia)
  task automatic measure_duty(input integer cycles, output integer ones, output integer total);
    integer k;
    begin
      ones = 0;
      total = 0;
      for (k=0; k<cycles; k=k+1) begin
        @(posedge clk);
        total = total + 1;
        if (pwm_out) ones = ones + 1;
      end
    end
  endtask

  initial begin
    uart_rx_line = 1'b1;
    arst_n = 1'b0;
    tx_log_clear();
    wait_cycles(20);
    arst_n = 1'b1;

    // 1) HELP
    $display("---- TEST HELP ----");
    tx_log_clear();
    uart_send_string("HELP", DIV, 1'b1);
    tx_log_collect(64);
    // La help es 33 bytes exactos:
    // "HELP: STATUS, DC##, POW2#, POW5#\n"
    begin
      string help_s;
      help_s = "HELP: STATUS, DC##, POW2#, POW5#\n";
      expect_string(help_s);
    end

    // 2) STATUS (debe mostrar F=xxxxxHz DC=yy%)
    $display("---- TEST STATUS ----");
    tx_log_clear();
    uart_send_string("STATUS", DIV, 1'b1);
    tx_log_collect(17);
    if (!ends_with_lf()) begin
      $display("ERROR: STATUS debe terminar en LF");
      $fatal;
    end else $display("OK: STATUS termina en LF (captura en onda/log)");

    // 3) DC50 -> OK y duty cambia
    $display("---- TEST DC50 ----");
    tx_log_clear();
    uart_send_string("DC50", DIV, 1'b1);
    tx_log_collect(3);
    expect_string("OK\n");

    // 4) DC100 -> FAIL (y no cambia duty)
    $display("---- TEST DC100 (invalid) ----");
    tx_log_clear();
    uart_send_string("DC100", DIV, 1'b1); // longitud inválida -> FAIL
    tx_log_collect(5);
    expect_string("FAIL\n");

    // 5) POW2=3 -> OK (baja frecuencia)
    $display("---- TEST POW2 ----");
    tx_log_clear();
    uart_send_string("POW23", DIV, 1'b1);
    tx_log_collect(3);
    expect_string("OK\n");

    // 6) POW5 invalid -> FAIL
    $display("---- TEST POW5 invalid ----");
    tx_log_clear();
    uart_send_string("POW59", DIV, 1'b1);
    tx_log_collect(5);
    expect_string("FAIL\n");

    // 7) Unknown -> FAIL
    $display("---- TEST UNKNOWN ----");
    tx_log_clear();
    uart_send_string("XYZ", DIV, 1'b1);
    tx_log_collect(5);
    expect_string("FAIL\n");

    // 8) Buffer overflow stress (40 bytes sin LF + LF)
    $display("---- TEST BUFFER OVERFLOW ----");
    tx_log_clear();
    begin
      integer i;
      for (i=0;i<40;i=i+1) uart_send_byte("A", DIV);
      uart_send_byte(8'h0A, DIV); // fin de string
    end
    // Comando desconocido -> FAIL
    tx_log_collect(5);
    expect_string("FAIL\n");

    // 9) Medición básica de PWM para evidencia (no estricta, solo sanity)
    $display("---- MEASURE PWM DUTY approx ----");
    begin
      integer ones,total;
      measure_duty(5000, ones, total);
      $display("INFO: pwm ones=%0d total=%0d approx=%0f%%", ones, total, (100.0*ones)/total);
    end

    $display("✅ ALL TESTS PASSED");
    $finish;
  end

endmodule
