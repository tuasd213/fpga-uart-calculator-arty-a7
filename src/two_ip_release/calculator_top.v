module calculator_top (
    input wire clk100,
    input wire btn_rst,
    input wire [1:0] sw,
    input wire uart_rx_pin,
    output wire uart_tx_pin,
    output wire [3:0] led
);

    wire rst;
    wire busy_led;
    wire calc_err_led;
    wire uart_err_led;

    reset_sync u_reset (
        .clk(clk100),
        .arst(btn_rst),
        .rst(rst)
    );

    calc_system_wrapper u_system (
        .clk100(clk100),
        .rst(rst),
        .sw(sw),
        .uart_rx_pin(uart_rx_pin),
        .uart_tx_pin(uart_tx_pin),

        .vio_baud_ovr(1'b0),
        .vio_baud_sel(2'b00),
        .vio_dec_comma(1'b0),

        .busy_led(busy_led),
        .err_led(calc_err_led),
        .uart_err_led(uart_err_led)
    );

    assign led[0] = ~rst;
    assign led[1] = busy_led;
    assign led[2] = calc_err_led;
    assign led[3] = uart_err_led;

endmodule
