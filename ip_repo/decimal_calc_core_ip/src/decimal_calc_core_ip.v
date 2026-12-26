`timescale 1ns / 1ps

module decimal_calc_core_ip #(
    parameter integer LED_STRETCH = 5_000_000,
    parameter [7:0]   DEC_CHAR    = 8'h2E
) (
    input  wire        clk,
    input  wire        rst,

    input  wire [7:0]  rx_fifo_data,
    input  wire        rx_fifo_empty,
    output wire        rx_fifo_rd,

    output wire        tx_fifo_wr,
    output wire [7:0]  tx_fifo_data,
    input  wire        tx_fifo_full,

    input  wire        vio_dec_comma,

    output wire        busy_led,
    output wire        err_led,

    output wire [2:0]  dbg_ctrl_st,
    output wire [2:0]  dbg_parser_st,
    output wire [2:0]  dbg_alu_st,
    output wire [5:0]  dbg_line_len,
    output wire [2:0]  dbg_op,
    output wire        dbg_a_neg,
    output wire [23:0] dbg_a_mag,
    output wire        dbg_b_neg,
    output wire [23:0] dbg_b_mag,
    output wire        dbg_res_neg,
    output wire [39:0] dbg_res_mag,
    output reg  [1:0]  dbg_err_code,
    output wire        dbg_p_done,
    output wire        dbg_a_done,
    output reg  [15:0] dbg_calc_cnt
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
    wire        c_hex;

    calc_ctrl u_ctrl (
        .clk      (clk),
        .rst      (rst),
        .rx_data  (rx_fifo_data),
        .rx_empty (rx_fifo_empty),
        .rx_rd    (rx_fifo_rd),
        .rd_addr  (ram_addr),
        .rd_data  (ram_ch),
        .p_start  (p_start),
        .p_len    (p_len),
        .p_done   (p_done),
        .p_err    (p_err),
        .a_start  (a_start),
        .a_done   (a_done),
        .a_div0   (a_div0),
        .f_start  (f_start),
        .f_kind   (f_kind),
        .f_ch     (f_ch),
        .f_done   (f_done),
        .busy     (c_busy),
        .err_led  (c_err),
        .dbg_st   (dbg_ctrl_st),
        .dbg_len  (dbg_line_len),
        .dbg_hex  (c_hex)
    );

    expr_parser u_parser (
        .clk    (clk),
        .rst    (rst),
        .start  (p_start),
        .len    (p_len),
        .addr   (ram_addr),
        .ch     (ram_ch),
        .done   (p_done),
        .err    (p_err),
        .op     (p_op),
        .a_neg  (p_a_neg),
        .a_mag  (p_a_mag),
        .b_neg  (p_b_neg),
        .b_mag  (p_b_mag),
        .dbg_st (dbg_parser_st)
    );

    alu u_alu (
        .clk     (clk),
        .rst     (rst),
        .start   (a_start),
        .op      (p_op),
        .a_neg   (p_a_neg),
        .a_mag   (p_a_mag),
        .b_neg   (p_b_neg),
        .b_mag   (p_b_mag),
        .done    (a_done),
        .div0    (a_div0),
        .res_neg (res_neg),
        .res_mag (res_mag),
        .dbg_st  (dbg_alu_st)
    );

    resp_fmt #(.DEC_CHAR(DEC_CHAR)) u_fmt (
        .clk            (clk),
        .rst            (rst),
        .start          (f_start),
        .kind           (f_kind),
        .ch             (f_ch),
        .neg            (res_neg),
        .mag            (res_mag),
        .dec_char_comma (vio_dec_comma),
        .done           (f_done),
        .tx_wr          (tx_fifo_wr),
        .tx_data        (tx_fifo_data),
        .tx_full        (tx_fifo_full)
    );

    calc_pulse_stretch #(.N(26), .CYCLES(LED_STRETCH)) u_ps_busy (
        .clk    (clk),
        .rst    (rst),
        .pulse  (c_busy),
        .active (busy_led)
    );

    always @(posedge clk) begin
        if (rst) begin
            dbg_err_code <= 2'd0;
            dbg_calc_cnt <= 16'd0;
        end else begin
            if (p_start) begin
                dbg_err_code <= 2'd0;
            end else if (p_done && (p_err != 2'd0)) begin
                dbg_err_code <= p_err;
            end else if (a_done && a_div0) begin
                dbg_err_code <= 2'd3;
            end

            if (a_done && !a_div0) begin
                dbg_calc_cnt <= dbg_calc_cnt + 16'd1;
            end
        end
    end

    assign err_led     = c_err;
    assign dbg_op      = p_op;
    assign dbg_a_neg   = p_a_neg;
    assign dbg_a_mag   = p_a_mag;
    assign dbg_b_neg   = p_b_neg;
    assign dbg_b_mag   = p_b_mag;
    assign dbg_res_neg = res_neg;
    assign dbg_res_mag = res_mag;
    assign dbg_p_done  = p_done;
    assign dbg_a_done  = a_done;
endmodule
