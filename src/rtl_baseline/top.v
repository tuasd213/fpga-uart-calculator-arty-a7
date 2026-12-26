module top #(
    parameter LED_STRETCH = 5_000_000,
    parameter [7:0] DEC_CHAR = 8'h2E
) (
    input  wire       clk100,
    input  wire       btn_rst,
    input  wire [1:0] sw,
    input  wire       uart_rx_pin,
    output wire       uart_tx_pin,
    output wire [3:0] led
);
    wire clk = clk100;

    wire rst;
    reset_sync u_rst (.clk(clk), .arst(btn_rst), .rst(rst));

    (* ASYNC_REG = "TRUE" *) reg [1:0] sw_a = 2'b00, sw_b = 2'b00;
    always @(posedge clk) begin sw_a <= sw; sw_b <= sw_a; end

    reg [15:0] inc;
    always @* case (sw_b)
        2'd0:    inc = 16'd1208;
        2'd1:    inc = 16'd9664;
        2'd2:    inc = 16'd101;
        default: inc = 16'd604;
    endcase

    wire tick16;
    baud_gen #(.W(16)) u_baud (.clk(clk), .rst(rst), .inc(inc), .tick16(tick16));

    wire [7:0] rx_byte;
    wire       rx_valid, rx_ferr;
    uart_rx u_rx (
        .clk(clk), .rst(rst), .tick16(tick16), .rxd(uart_rx_pin),
        .data(rx_byte), .valid(rx_valid), .frame_err(rx_ferr)
    );

    wire [7:0] rxf_data;
    wire       rxf_empty, rxf_full, rxf_rd;
    sync_fifo #(.DW(8), .AW(4)) u_rxf (
        .clk(clk), .rst(rst),
        .wr_en(rx_valid), .wr_data(rx_byte), .full(rxf_full),
        .rd_en(rxf_rd), .rd_data(rxf_data), .empty(rxf_empty)
    );

    wire [4:0]  ram_addr;
    wire [7:0]  ram_ch;
    wire        p_start, p_done, a_start, a_done, a_div0;
    wire [5:0]  p_len;
    wire [1:0]  p_err;
    wire [2:0]  p_op;
    wire        p_a_neg, p_b_neg;
    wire [23:0] p_a_mag, p_b_mag;
    wire        res_neg;
    wire [39:0] res_mag;
    wire        f_start, f_done;
    wire [3:0]  f_kind;
    wire [7:0]  f_ch;
    wire        c_busy, c_err;

    calc_ctrl u_ctrl (
        .clk(clk), .rst(rst),
        .rx_data(rxf_data), .rx_empty(rxf_empty), .rx_rd(rxf_rd),
        .rd_addr(ram_addr), .rd_data(ram_ch),
        .p_start(p_start), .p_len(p_len), .p_done(p_done), .p_err(p_err),
        .a_start(a_start), .a_done(a_done), .a_div0(a_div0),
        .f_start(f_start), .f_kind(f_kind), .f_ch(f_ch), .f_done(f_done),
        .busy(c_busy), .err_led(c_err)
    );

    expr_parser u_parser (
        .clk(clk), .rst(rst), .start(p_start), .len(p_len),
        .addr(ram_addr), .ch(ram_ch),
        .done(p_done), .err(p_err), .op(p_op),
        .a_neg(p_a_neg), .a_mag(p_a_mag), .b_neg(p_b_neg), .b_mag(p_b_mag)
    );

    alu u_alu (
        .clk(clk), .rst(rst), .start(a_start), .op(p_op),
        .a_neg(p_a_neg), .a_mag(p_a_mag), .b_neg(p_b_neg), .b_mag(p_b_mag),
        .done(a_done), .div0(a_div0), .res_neg(res_neg), .res_mag(res_mag)
    );

    wire       tx_wr, txf_full, txf_empty, txf_rd, tx_ready;
    wire [7:0] tx_data, txf_data;

    resp_fmt #(.DEC_CHAR(DEC_CHAR)) u_fmt (
        .clk(clk), .rst(rst),
        .start(f_start), .kind(f_kind), .ch(f_ch), .neg(res_neg), .mag(res_mag),
        .done(f_done),
        .tx_wr(tx_wr), .tx_data(tx_data), .tx_full(txf_full)
    );

    sync_fifo #(.DW(8), .AW(4)) u_txf (
        .clk(clk), .rst(rst),
        .wr_en(tx_wr), .wr_data(tx_data), .full(txf_full),
        .rd_en(txf_rd), .rd_data(txf_data), .empty(txf_empty)
    );

    assign txf_rd = tx_ready & ~txf_empty;
    uart_tx u_tx (
        .clk(clk), .rst(rst), .tick16(tick16),
        .data(txf_data), .valid(~txf_empty), .ready(tx_ready), .txd(uart_tx_pin)
    );

    wire busy_led, ferr_led;
    pulse_stretch #(.CYCLES(LED_STRETCH)) u_ps1 (.clk(clk), .rst(rst), .pulse(c_busy), .active(busy_led));
    pulse_stretch #(.CYCLES(LED_STRETCH)) u_ps2 (.clk(clk), .rst(rst),
                  .pulse(rx_ferr | (rx_valid & rxf_full)), .active(ferr_led));

    assign led = {ferr_led, c_err, busy_led, ~rst};
endmodule
