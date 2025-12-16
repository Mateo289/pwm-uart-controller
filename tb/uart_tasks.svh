`timescale 1ns/1ps
task automatic wait_cycles(input integer n);
  integer k;
  begin
    for (k=0; k<n; k=k+1) @(posedge clk);
  end
endtask

task automatic uart_send_byte(input [7:0] data, input integer DIV);
  integer i;
  begin
    // start
    uart_rx_line = 1'b0;
    wait_cycles(DIV);

    // data bits LSB first
    for (i=0; i<8; i=i+1) begin
      uart_rx_line = data[i];
      wait_cycles(DIV);
    end

    // stop
    uart_rx_line = 1'b1;
    wait_cycles(DIV);

    // inter-byte rest >= 1 bit-time
    wait_cycles(DIV);
  end
endtask

task automatic uart_send_string(input string s, input integer DIV, input bit add_lf);
  integer idx;
  begin
    for (idx=0; idx<s.len(); idx=idx+1)
      uart_send_byte(s[idx], DIV);
    if (add_lf)
      uart_send_byte(8'h0A, DIV); // '\n'
  end
endtask
