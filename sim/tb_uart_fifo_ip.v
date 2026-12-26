`timescale 1ns/1ps
module tb_uart_fifo_ip;
    reg        clk          = 1'b0;
    reg        rst          = 1'b1;
    reg  [1:0] sw_baud      = 2'b00;
    reg        vio_baud_ovr = 1'b0;
    reg  [1:0] vio_baud_sel = 2'b00;
    wire [1:0] active_baud_sel;
    reg        uart_rx_pin  = 1'b1;
    wire       uart_tx_pin;

    wire [7:0] rx_fifo_data;
    wire       rx_fifo_empty;
    reg        rx_fifo_rd   = 1'b0;
    reg        tx_fifo_wr   = 1'b0;
    reg  [7:0] tx_fifo_data = 8'd0;
    wire       tx_fifo_full;
    wire       uart_err_led;

    wire [7:0] dbg_rx_byte;
    wire       dbg_rx_valid, dbg_rx_ferr, dbg_rxf_full, dbg_txf_empty, dbg_tx_ready;

    always #5 clk = ~clk;

    uart_fifo_ip #(
        .CLK_FREQ_HZ (100_000_000),
        .FIFO_AW     (4),
        .LED_STRETCH (200)
    ) dut (
        .clk             (clk),
        .rst             (rst),
        .sw_baud         (sw_baud),
        .vio_baud_ovr    (vio_baud_ovr),
        .vio_baud_sel    (vio_baud_sel),
        .active_baud_sel (active_baud_sel),
        .uart_rx_pin     (uart_rx_pin),
        .uart_tx_pin     (uart_tx_pin),
        .rx_fifo_data    (rx_fifo_data),
        .rx_fifo_empty   (rx_fifo_empty),
        .rx_fifo_rd      (rx_fifo_rd),
        .tx_fifo_wr      (tx_fifo_wr),
        .tx_fifo_data    (tx_fifo_data),
        .tx_fifo_full    (tx_fifo_full),
        .uart_err_led    (uart_err_led),
        .dbg_rx_byte     (dbg_rx_byte),
        .dbg_rx_valid    (dbg_rx_valid),
        .dbg_rx_ferr     (dbg_rx_ferr),
        .dbg_rxf_full    (dbg_rxf_full),
        .dbg_txf_empty   (dbg_txf_empty),
        .dbg_tx_ready    (dbg_tx_ready)
    );

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    task check(input cond, input [8*56-1:0] msg);
        begin
            if (cond) begin
                pass_cnt = pass_cnt + 1;
                $display("[PASS] %0s", msg);
            end else begin
                fail_cnt = fail_cnt + 1;
                $display("[FAIL] %0s", msg);
            end
        end
    endtask

    task send_uart_rx(input [7:0] b, input integer bns, input stop_bit);
        integer i;
        begin
            uart_rx_pin = 1'b0; #(bns);
            for (i = 0; i < 8; i = i + 1) begin
                uart_rx_pin = b[i]; #(bns);
            end
            uart_rx_pin = stop_bit; #(bns);
            uart_rx_pin = 1'b1; #(bns);
        end
    endtask

    task recv_uart_tx(output [7:0] b, input integer bns);
        integer i;
        begin
            @(negedge uart_tx_pin);
            #(bns + bns/2);
            for (i = 0; i < 8; i = i + 1) begin
                b[i] = uart_tx_pin;
                #(bns);
            end
        end
    endtask

    reg [7:0] rx_got, tx_got;
    reg [7:0] exp_buf [0:16];
    integer   idx, ridx, tx_ok;
    reg       ferr_seen;
    reg       full_seen;

    always @(posedge clk) begin
        if (rst) ferr_seen <= 1'b0;
        else if (dbg_rx_ferr) ferr_seen <= 1'b1;
    end

    initial begin
        $display("======================================================================");
        $display("   UNIT TEST CUSTOM IP 1: uart_fifo_ip (100 MHz, FIFO 16x8 LUTRAM)    ");
        $display("======================================================================");
        #100 rst = 1'b0;
        #100;

        check(rx_fifo_empty === 1'b1 && tx_fifo_full === 1'b0 && uart_tx_pin === 1'b1 && active_baud_sel === 2'b00,
              "TC01 Reset state (FIFO empty, TX idle=1, 115200)");

        send_uart_rx(8'h41, 8681, 1'b1);
        send_uart_rx(8'h35, 8681, 1'b1);
        #500;
        check(rx_fifo_empty === 1'b0 && rx_fifo_data === 8'h41,
              "TC02a RX 115200 byte 1 ('A'=0x41) FWFT ready");
        @(negedge clk); rx_fifo_rd = 1'b1; @(posedge clk); #1; rx_fifo_rd = 1'b0;
        check(rx_fifo_empty === 1'b0 && rx_fifo_data === 8'h35,
              "TC02b RX 115200 byte 2 ('5'=0x35) after pop");
        @(negedge clk); rx_fifo_rd = 1'b1; @(posedge clk); #1; rx_fifo_rd = 1'b0;
        check(rx_fifo_empty === 1'b1,
              "TC02c RX FIFO empty after reading 2 bytes");

        vio_baud_sel = 2'b01;
        vio_baud_ovr = 1'b1;
        #100;
        check(active_baud_sel === 2'b01, "TC03a VIO baud override -> 921600 (01)");

        full_seen = 1'b0;
        tx_ok     = 1;
        fork
            begin : writer_blk
                for (idx = 0; idx < 17; idx = idx + 1) begin
                    exp_buf[idx] = 8'h30 + idx[7:0];
                    @(negedge clk);
                    tx_fifo_data = exp_buf[idx];
                    tx_fifo_wr   = 1'b1;
                    @(posedge clk);
                    #1;
                    if (tx_fifo_full) full_seen = 1'b1;
                end
                @(negedge clk); tx_fifo_wr = 1'b0; #1;
                if (tx_fifo_full) full_seen = 1'b1;
            end
            begin : reader_blk
                for (ridx = 0; ridx < 17; ridx = ridx + 1) begin
                    recv_uart_tx(tx_got, 1085);
                    if (tx_got !== (8'h30 + ridx[7:0])) tx_ok = 0;
                end
            end
        join
        #2000;
        check(full_seen === 1'b1,
              "TC03b TX FIFO full flag asserted at 16 buffered bytes");
        check(tx_ok == 1 && dbg_txf_empty === 1'b1,
              "TC03c All 17 bytes transmitted accurately @ 921600");

        send_uart_rx(8'h5A, 1085, 1'b0);
        #200;
        check(ferr_seen === 1'b1 && uart_err_led === 1'b1 && rx_fifo_empty === 1'b1,
              "TC04 Frame error detected, LED active, byte dropped");

        #15000;
        while (!rx_fifo_empty) begin
            @(negedge clk); rx_fifo_rd = 1'b1; @(posedge clk); #1; rx_fifo_rd = 1'b0;
        end

        vio_baud_sel = 2'b10;
        #200;
        check(active_baud_sel === 2'b10, "TC05a VIO baud override -> 9600 (10)");
        send_uart_rx(8'h2B, 104167, 1'b1);
        #500;
        rx_got = rx_fifo_data;
        check(rx_fifo_empty === 1'b0 && rx_got === 8'h2B,
              "TC05b RX '+' (0x2B) accurately @ 9600 baud");

        $display("======================================================================");
        $display("  KET QUA IP 1 (uart_fifo_ip): PASS = %0d / %0d | FAIL = %0d",
                 pass_cnt, pass_cnt + fail_cnt, fail_cnt);
        $display("======================================================================");
        $finish;
    end
endmodule
