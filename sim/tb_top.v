`timescale 1ns/1ps
module tb_top;
    localparam [1:0] SW = 2'b01;
    localparam integer BIT_NS = (SW == 2'b00) ? 8681 :
                                (SW == 2'b01) ? 1085 :
                                (SW == 2'b10) ? 104167 : 17361;

    reg        clk100 = 1'b0;
    reg        btn_rst = 1'b1;
    reg  [1:0] sw = SW;
    reg        uart_rx_pin = 1'b1;
    wire       uart_tx_pin;
    wire [3:0] led;

    always #5 clk100 = ~clk100;

    top #(.LED_STRETCH(1000)) dut (
        .clk100(clk100), .btn_rst(btn_rst), .sw(sw),
        .uart_rx_pin(uart_rx_pin), .uart_tx_pin(uart_tx_pin), .led(led)
    );

    reg [7:0]       rxb;
    reg [8*32-1:0]  cur       = 0;
    reg [8*32-1:0]  last_line = 0;
    integer         line_cnt  = 0;
    integer         k;

    task on_byte(input [7:0] b);
        begin
            $write("%c", b);
            if (b == 8'h0A) begin
                if (cur != 0) begin last_line = cur; line_cnt = line_cnt + 1; end
                cur = 0;
            end else if (b != 8'h0D)
                cur = {cur[8*31-1:0], b};
        end
    endtask

    initial begin
        wait (btn_rst == 1'b0);
        #2000;
        forever begin
            @(negedge uart_tx_pin);
            #(BIT_NS + BIT_NS/2);
            for (k = 0; k < 8; k = k + 1) begin
                rxb[k] = uart_tx_pin;
                #(BIT_NS);
            end
            on_byte(rxb);
        end
    end

    task send_byte(input [7:0] b);
        integer i;
        begin
            uart_rx_pin = 1'b0;  #(BIT_NS);
            for (i = 0; i < 8; i = i + 1) begin
                uart_rx_pin = b[i];  #(BIT_NS);
            end
            uart_rx_pin = 1'b1;  #(BIT_NS);
        end
    endtask

    integer errors = 0;
    integer ntests = 0;

    task run(input [8*24-1:0] expr, input [8*16-1:0] expect);
        integer i, target, tmo;
        reg [7:0] c;
        begin
            target = line_cnt + 2;
            for (i = 23; i >= 0; i = i - 1) begin
                c = expr[8*i +: 8];
                if (c != 8'h00) send_byte(c);
            end
            tmo = 0;
            while (line_cnt < target && tmo < 3000) begin #1000; tmo = tmo + 1; end
            ntests = ntests + 1;
            if (line_cnt != target || last_line !== {{(8*16){1'b0}}, expect}) begin
                errors = errors + 1;
                $display("\n>>> FAIL: gui '%0s'  mong doi '%0s'  nhan duoc '%0s'", expr, expect, last_line);
            end
        end
    endtask

    initial begin
        #200 btn_rst = 1'b0;

        begin : wait_banner
            integer t;
            t = 0;
            while (line_cnt < 1 && t < 3000) begin #1000; t = t + 1; end
            if (line_cnt < 1) begin $display("FAIL: khong thay CALC READY"); errors = errors + 1; end
        end

        run("3213+43=",            "3256.00");
        run("45-50=",              "-5.00");
        run("-8+-86=",             "-94.00");
        run("-3-5=",               "-8.00");
        run("10045+435=",          "10480.00");
        run("12*12=",              "144.00");
        run("100/8=",              "12.50");
        run("17%5=",               "2.00");

        run("3.5*2.25=",           "7.88");
        run("10/3=",               "3.33");
        run("2/3=",                "0.67");
        run("0.1+0.2=",            "0.30");
        run("45-50.5=",            "-5.50");
        run("-7/2=",               "-3.50");
        run("7,5%2=",              "1.50");
        run("3,4+4,5=",            "7.90");
        run("1.005*2=",            "2.02");
        run("2.675*1=",            "2.68");
        run("5.+.5=",              "5.50");
        run("-0.01*0.01=",         "0.00");
        run("0.02/3=",             "0.01");
        run("99999.99*99999.99=",  "9999998000.00");
        run("99999.99/0.01=",      "9999999.00");

        run("1/0=",                "ERR: DIV0");
        run("5%0=",                "ERR: DIV0");
        run("3,4+4,5,6=",          "ERR: SYNTAX");
        run("1.2.3+1=",            "ERR: SYNTAX");
        run("12+=",                "ERR: SYNTAX");
        run("100000+1=",           "ERR: OVF");
        run("99999.995+1=",        "ERR: OVF");

        run("2.5*3\015",           "7.50");
        run("1.5+1x",              "0x00000000FA");

        #10000;
        if (errors == 0) $display("\n=== ALL TESTS PASSED (%0d tests) ===", ntests);
        else             $display("\n=== %0d / %0d TESTS FAILED ===", errors, ntests);
        $finish;
    end

    initial begin
        #400_000_000;
        $display("WATCHDOG: mo phong qua lau");
        $finish;
    end
endmodule
