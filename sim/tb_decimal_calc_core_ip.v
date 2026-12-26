`timescale 1ns/1ps
module tb_decimal_calc_core_ip;
    reg        clk           = 1'b0;
    reg        rst           = 1'b1;
    reg  [7:0] rx_fifo_data  = 8'd0;
    reg        rx_fifo_empty = 1'b1;
    wire       rx_fifo_rd;
    wire       tx_fifo_wr;
    wire [7:0] tx_fifo_data;
    reg        tx_fifo_full  = 1'b0;
    reg        vio_dec_comma = 1'b0;
    wire       busy_led, err_led;

    wire [2:0]  dbg_ctrl_st, dbg_parser_st, dbg_alu_st, dbg_op;
    wire [5:0]  dbg_line_len;
    wire        dbg_a_neg, dbg_b_neg, dbg_res_neg, dbg_p_done, dbg_a_done;
    wire [23:0] dbg_a_mag, dbg_b_mag;
    wire [39:0] dbg_res_mag;
    wire [1:0]  dbg_err_code;
    wire [15:0] dbg_calc_cnt;

    always #5 clk = ~clk;

    decimal_calc_core_ip #(
        .LED_STRETCH (50),
        .DEC_CHAR    (8'h2E)
    ) dut (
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

    reg [8*32-1:0] cur       = 0;
    reg [8*32-1:0] last_line = 0;
    integer        line_cnt  = 0;
    integer        alu_cyc   = 0;
    reg            alu_meas  = 1'b0;
    integer        last_alu_cyc = 0;

    always @(posedge clk) begin
        if (rst) begin
            alu_meas <= 1'b0;
            alu_cyc  <= 0;
        end else begin
            if (dbg_p_done && dbg_err_code == 2'd0) begin
                alu_meas <= 1'b1;
                alu_cyc  <= 0;
            end else if (alu_meas) begin
                alu_cyc <= alu_cyc + 1;
                if (dbg_a_done) begin
                    last_alu_cyc <= alu_cyc;
                    alu_meas     <= 1'b0;
                end
            end

            if (tx_fifo_wr && !tx_fifo_full) begin
                if (tx_fifo_data == 8'h0A) begin
                    if (cur != 0) begin
                        last_line <= cur;
                        line_cnt  <= line_cnt + 1;
                    end
                    cur <= 0;
                end else if (tx_fifo_data != 8'h0D) begin
                    cur <= {cur[8*31-1:0], tx_fifo_data};
                end
            end
        end
    end

    task push_rx(input [7:0] b);
        begin
            @(negedge clk);
            rx_fifo_data  = b;
            rx_fifo_empty = 1'b0;
            @(posedge clk);
            while (!rx_fifo_rd) @(posedge clk);
            #1;
            rx_fifo_empty = 1'b1;
        end
    endtask

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    task run_core(input [8*24-1:0] expr, input [8*16-1:0] expect, input [1:0] exp_err, input bp_test);
        integer i, target, cyc;
        reg [7:0] c;
        begin
            target = line_cnt + 2;
            for (i = 23; i >= 0; i = i - 1) begin
                c = expr[8*i +: 8];
                if (c != 8'h00) push_rx(c);
            end
            cyc = 0;
            while (line_cnt < target && cyc < 2000) begin
                @(negedge clk);
                if (bp_test) tx_fifo_full = (cyc[1:0] == 2'b11);
                else         tx_fifo_full = 1'b0;
                @(posedge clk);
                cyc = cyc + 1;
            end
            tx_fifo_full = 1'b0;
            @(posedge clk);
            if (line_cnt == target && last_line === {{(8*16){1'b0}}, expect} && dbg_err_code === exp_err) begin
                pass_cnt = pass_cnt + 1;
                $display("[PASS] expr='%0s' -> '%0s' | a=%0d b=%0d res=%0d neg=%b err=%0d cnt=%0d alu_cyc=%0d",
                         expr, last_line, dbg_a_mag, dbg_b_mag, dbg_res_mag, dbg_res_neg,
                         dbg_err_code, dbg_calc_cnt, last_alu_cyc);
            end else begin
                fail_cnt = fail_cnt + 1;
                $display("[FAIL] expr='%0s' | exp='%0s'(err=%0d) got='%0s'(err=%0d)",
                         expr, expect, exp_err, last_line, dbg_err_code);
            end
        end
    endtask

    initial begin
        $display("======================================================================");
        $display(" UNIT TEST CUSTOM IP 2: decimal_calc_core_ip (Truc tiep qua FIFO)     ");
        $display("======================================================================");
        #50 rst = 1'b0;

        repeat (200) @(posedge clk);
        if (line_cnt == 1 && last_line === {{(8*22){1'b0}}, "CALC READY"}) begin
            pass_cnt = pass_cnt + 1;
            $display("[PASS] BOOT BANNER -> 'CALC READY'");
        end else begin
            fail_cnt = fail_cnt + 1;
            $display("[FAIL] BOOT BANNER got='%0s'", last_line);
        end

        run_core("12.34+56.78=",  "69.12",        2'd0, 1'b0);
        run_core("45-50.5=",      "-5.50",        2'd0, 1'b0);
        run_core("3.5*2.25=",     "7.88",         2'd0, 1'b0);
        run_core("-7/2=",         "-3.50",        2'd0, 1'b0);
        run_core("10/3=",         "3.33",         2'd0, 1'b0);
        run_core("2/3=",          "0.67",         2'd0, 1'b0);
        run_core("7,5%2=",        "1.50",         2'd0, 1'b0);
        run_core("-0.01*0.01=",   "0.00",         2'd0, 1'b0);

        run_core("1/0=",          "ERR: DIV0",    2'd3, 1'b0);
        run_core("1.2.3+1=",      "ERR: SYNTAX",  2'd2, 1'b0);
        run_core("100000+1=",     "ERR: OVF",     2'd1, 1'b0);

        run_core("1.5+1x",        "0x00000000FA", 2'd0, 1'b0);
        vio_dec_comma = 1'b1;
        run_core("3.5*2.25=",     "7,88",         2'd0, 1'b1);
        vio_dec_comma = 1'b0;

        push_rx("1"); push_rx("2"); push_rx("3"); push_rx(8'h08);
        run_core("+1=",           "13.00",        2'd0, 1'b0);

        $display("======================================================================");
        $display("  KET QUA IP 2 (decimal_calc_core_ip): PASS = %0d / %0d | FAIL = %0d",
                 pass_cnt, pass_cnt + fail_cnt, fail_cnt);
        $display("======================================================================");
        $finish;
    end
endmodule
