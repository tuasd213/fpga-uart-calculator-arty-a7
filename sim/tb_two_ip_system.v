`timescale 1ns/1ps
module tb_two_ip_system;
    reg        clk           = 1'b0;
    reg        rst           = 1'b1;
    reg  [1:0] sw_baud       = 2'b01;
    reg        vio_baud_ovr  = 1'b0;
    reg  [1:0] vio_baud_sel  = 2'b00;
    reg        vio_dec_comma = 1'b0;
    reg        uart_rx_pin   = 1'b1;
    wire       uart_tx_pin;

    wire [7:0] rx_fifo_data;
    wire       rx_fifo_empty;
    wire       rx_fifo_rd;
    wire       tx_fifo_wr;
    wire [7:0] tx_fifo_data;
    wire       tx_fifo_full;

    wire [1:0] active_baud_sel;
    wire       uart_err_led, busy_led, err_led;
    wire [7:0] dbg_rx_byte;
    wire       dbg_rx_valid, dbg_rx_ferr, dbg_rxf_full, dbg_txf_empty, dbg_tx_ready;
    wire [2:0] dbg_ctrl_st, dbg_parser_st, dbg_alu_st, dbg_op;
    wire [5:0] dbg_line_len;
    wire       dbg_a_neg, dbg_b_neg, dbg_res_neg, dbg_p_done, dbg_a_done;
    wire [23:0] dbg_a_mag, dbg_b_mag;
    wire [39:0] dbg_res_mag;
    wire [1:0]  dbg_err_code;
    wire [15:0] dbg_calc_cnt;

    always #5 clk = ~clk;

    uart_fifo_ip #(
        .CLK_FREQ_HZ (100_000_000),
        .FIFO_AW     (4),
        .LED_STRETCH (1000)
    ) u_uart_ip (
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

    decimal_calc_core_ip #(
        .LED_STRETCH (1000),
        .DEC_CHAR    (8'h2E)
    ) u_calc_ip (
        .clk           (clk),
        .rst           (rst),
        .rx_fifo_data  (rx_fifo_data),
        .rx_fifo_empty (rx_fifo_empty),
        .rx_fifo_rd    (rx_fifo_rd),
        .tx_fifo_wr    (tx_fifo_wr),
        .tx_fifo_data  (tx_fifo_data),
        .tx_fifo_full  (tx_fifo_full),
        .vio_dec_comma (vio_dec_comma),
        .busy_led      (busy_led),
        .err_led       (err_led),
        .dbg_ctrl_st   (dbg_ctrl_st),
        .dbg_parser_st (dbg_parser_st),
        .dbg_alu_st    (dbg_alu_st),
        .dbg_line_len  (dbg_line_len),
        .dbg_op        (dbg_op),
        .dbg_a_neg     (dbg_a_neg),
        .dbg_a_mag     (dbg_a_mag),
        .dbg_b_neg     (dbg_b_neg),
        .dbg_b_mag     (dbg_b_mag),
        .dbg_res_neg   (dbg_res_neg),
        .dbg_res_mag   (dbg_res_mag),
        .dbg_err_code  (dbg_err_code),
        .dbg_p_done    (dbg_p_done),
        .dbg_a_done    (dbg_a_done),
        .dbg_calc_cnt  (dbg_calc_cnt)
    );

    integer bit_ns = 1085;

    task set_sim_baud(input [1:0] sel);
        begin
            case (sel)
                2'b00: bit_ns = 8681;
                2'b01: bit_ns = 1085;
                2'b10: bit_ns = 104167;
                2'b11: bit_ns = 17361;
            endcase
        end
    endtask

    reg [7:0]      rxb;
    reg [8*32-1:0] cur       = 0;
    reg [8*32-1:0] last_line = 0;
    integer        line_cnt  = 0;
    integer        k;

    task on_byte(input [7:0] b);
        begin
            if (b == 8'h0A) begin
                if (cur != 0) begin
                    last_line = cur;
                    line_cnt  = line_cnt + 1;
                end
                cur = 0;
            end else if (b != 8'h0D) begin
                cur = {cur[8*31-1:0], b};
            end
        end
    endtask

    initial begin
        wait (rst == 1'b0);
        #20;
        forever begin
            @(negedge uart_tx_pin);
            #(bit_ns + bit_ns/2);
            for (k = 0; k < 8; k = k + 1) begin
                rxb[k] = uart_tx_pin;
                #(bit_ns);
            end
            on_byte(rxb);
        end
    end

    task send_byte(input [7:0] b);
        integer i;
        begin
            uart_rx_pin = 1'b0; #(bit_ns);
            for (i = 0; i < 8; i = i + 1) begin
                uart_rx_pin = b[i]; #(bit_ns);
            end
            uart_rx_pin = 1'b1; #(bit_ns);
        end
    endtask

    integer errors = 0;
    integer ntests = 0;

    task run_expr(input [8*24-1:0] expr, input [8*16-1:0] expect, input [1:0] exp_err);
        integer i, target, tmo;
        reg [7:0] c;
        begin
            target = line_cnt + 2;
            for (i = 23; i >= 0; i = i - 1) begin
                c = expr[8*i +: 8];
                if (c != 8'h00) send_byte(c);
            end
            tmo = 0;
            while (line_cnt < target && tmo < 25000) begin #1000; tmo = tmo + 1; end
            ntests = ntests + 1;
            if (line_cnt != target || last_line !== {{(8*16){1'b0}}, expect} || dbg_err_code !== exp_err) begin
                errors = errors + 1;
                $display("[FAIL] #%02d expr='%0s' | expect='%0s'(err=%0d) | got='%0s'(err=%0d)",
                         ntests, expr, expect, exp_err, last_line, dbg_err_code);
            end else begin
                $display("[PASS] #%02d expr='%0s' -> '%0s' (err=%0d, calc_cnt=%0d)",
                         ntests, expr, last_line, dbg_err_code, dbg_calc_cnt);
            end
        end
    endtask

    task wait_banner_check;
        integer target, tmo;
        begin
            target = line_cnt + 1;
            tmo = 0;
            while (line_cnt < target && tmo < 25000) begin #1000; tmo = tmo + 1; end
            ntests = ntests + 1;
            if (line_cnt < target || last_line !== {{(8*22){1'b0}}, "CALC READY"}) begin
                errors = errors + 1;
                $display("[FAIL] #%02d BANNER expect='CALC READY' got='%0s'", ntests, last_line);
            end else begin
                $display("[PASS] #%02d BANNER -> '%0s'", ntests, last_line);
            end
        end
    endtask

    initial begin
        $display("======================================================================");
        $display("  BAT DAU MO PHONG KIEM CHUNG 2 CUSTOM IP: uart_fifo_ip + calc_core   ");
        $display("======================================================================");
        set_sim_baud(2'b01);
        #200 rst = 1'b0;

        wait_banner_check();

        run_expr("3213+43=",           "3256.00",       2'd0);
        run_expr("45-50=",             "-5.00",         2'd0);
        run_expr("-8+-86=",            "-94.00",        2'd0);
        run_expr("-3-5=",              "-8.00",         2'd0);
        run_expr("10045+435=",         "10480.00",      2'd0);
        run_expr("12*12=",             "144.00",        2'd0);
        run_expr("100/8=",             "12.50",         2'd0);
        run_expr("17%5=",              "2.00",          2'd0);

        run_expr("3.5*2.25=",          "7.88",          2'd0);
        run_expr("10/3=",              "3.33",          2'd0);
        run_expr("2/3=",               "0.67",          2'd0);
        run_expr("0.1+0.2=",           "0.30",          2'd0);
        run_expr("45-50.5=",           "-5.50",         2'd0);
        run_expr("-7/2=",              "-3.50",         2'd0);
        run_expr("7,5%2=",             "1.50",          2'd0);
        run_expr("3,4+4,5=",           "7.90",          2'd0);
        run_expr("1.005*2=",           "2.02",          2'd0);
        run_expr("2.675*1=",           "2.68",          2'd0);
        run_expr("5.+.5=",             "5.50",          2'd0);
        run_expr("-0.01*0.01=",        "0.00",          2'd0);
        run_expr("0.02/3=",            "0.01",          2'd0);
        run_expr("99999.99*99999.99=", "9999998000.00", 2'd0);
        run_expr("99999.99/0.01=",     "9999999.00",    2'd0);

        run_expr("1/0=",               "ERR: DIV0",     2'd3);
        run_expr("5%0=",               "ERR: DIV0",     2'd3);
        run_expr("3,4+4,5,6=",         "ERR: SYNTAX",   2'd2);
        run_expr("1.2.3+1=",           "ERR: SYNTAX",   2'd2);
        run_expr("12+=",               "ERR: SYNTAX",   2'd2);
        run_expr("100000+1=",          "ERR: OVF",      2'd1);
        run_expr("99999.995+1=",       "ERR: OVF",      2'd1);

        run_expr("2.5*3\015",          "7.50",          2'd0);
        run_expr("1.5+1x",             "0x00000000FA",  2'd0);

        $display("--- Kiem tra VIO: doi dau thap phan sang dau phay ',' ---");
        vio_dec_comma = 1'b1;
        #200;
        run_expr("3.5*2.25=",          "7,88",          2'd0);
        run_expr("-7/2=",              "-3,50",         2'd0);
        vio_dec_comma = 1'b0;
        #200;
        run_expr("10/3=",              "3.33",          2'd0);

        $display("--- Kiem tra VIO: ghi de baud rate dong sang 115200 ---");
        vio_baud_sel = 2'b00;
        vio_baud_ovr = 1'b1;
        set_sim_baud(2'b00);
        #500;
        ntests = ntests + 1;
        if (active_baud_sel !== 2'b00) begin
            errors = errors + 1;
            $display("[FAIL] #%02d VIO active_baud_sel=%b (expect 00)", ntests, active_baud_sel);
        end else begin
            $display("[PASS] #%02d VIO active_baud_sel=00 (115200 baud)", ntests);
        end
        run_expr("12.34+56.78=",       "69.12",         2'd0);

        $display("--- Kiem tra VIO: reset mem & khoi phuc thanh ghi debug ---");
        vio_baud_ovr = 1'b0;
        set_sim_baud(2'b01);
        #500;
        rst = 1'b1;
        #200;
        rst = 1'b0;
        wait_banner_check();
        ntests = ntests + 1;
        if (dbg_calc_cnt !== 16'd0 || dbg_res_mag !== 40'd0 || dbg_err_code !== 2'd0) begin
            errors = errors + 1;
            $display("[FAIL] #%02d Reset debug regs failed: cnt=%0d res=%0d err=%0d",
                     ntests, dbg_calc_cnt, dbg_res_mag, dbg_err_code);
        end else begin
            $display("[PASS] #%02d Reset mem OK (calc_cnt=0, res_mag=0, err_code=0)", ntests);
        end

        #5000;
        $display("======================================================================");
        if (errors == 0)
            $display("  KET QUA: ALL TESTS PASSED (%0d / %0d tests)", ntests, ntests);
        else
            $display("  KET QUA: %0d / %0d TESTS FAILED", errors, ntests);
        $display("======================================================================");
        $finish;
    end

    initial begin
        #500_000_000;
        $display("WATCHDOG: mo phong qua lau");
        $finish;
    end
endmodule
