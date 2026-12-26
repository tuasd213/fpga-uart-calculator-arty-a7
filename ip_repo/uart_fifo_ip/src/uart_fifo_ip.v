`timescale 1ns / 1ps

module uart_fifo_ip #(
    parameter integer CLK_FREQ_HZ = 100_000_000,
    parameter integer FIFO_AW     = 4,
    parameter integer LED_STRETCH = 5_000_000
) (
    input  wire       clk,
    input  wire       rst,

    input  wire [1:0] sw_baud,
    input  wire       vio_baud_ovr,
    input  wire [1:0] vio_baud_sel,
    output wire [1:0] active_baud_sel,

    input  wire       uart_rx_pin,
    output wire       uart_tx_pin,

    output wire [7:0] rx_fifo_data,
    output wire       rx_fifo_empty,
    input  wire       rx_fifo_rd,

    input  wire       tx_fifo_wr,
    input  wire [7:0] tx_fifo_data,
    output wire       tx_fifo_full,

    output wire       uart_err_led,

    output wire [7:0] dbg_rx_byte,
    output wire       dbg_rx_valid,
    output wire       dbg_rx_ferr,
    output wire       dbg_rxf_full,
    output wire       dbg_txf_empty,
    output wire       dbg_tx_ready
);

    localparam [63:0] FCLK64     = CLK_FREQ_HZ;
    localparam [63:0] INC0_CALC  = ((64'd16 * 64'd115200 * 64'd65536) + (FCLK64 >> 1)) / FCLK64;
    localparam [63:0] INC1_CALC  = ((64'd16 * 64'd921600 * 64'd65536) + (FCLK64 >> 1)) / FCLK64;
    localparam [63:0] INC2_CALC  = ((64'd16 * 64'd9600   * 64'd65536) + (FCLK64 >> 1)) / FCLK64;
    localparam [63:0] INC3_CALC  = ((64'd16 * 64'd57600  * 64'd65536) + (FCLK64 >> 1)) / FCLK64;
    localparam [15:0] INC_115200 = INC0_CALC[15:0];
    localparam [15:0] INC_921600 = INC1_CALC[15:0];
    localparam [15:0] INC_9600   = INC2_CALC[15:0];
    localparam [15:0] INC_57600  = INC3_CALC[15:0];

    (* ASYNC_REG = "TRUE" *) reg [1:0] sw_a = 2'b00, sw_b = 2'b00;
    always @(posedge clk) begin
        sw_a <= sw_baud;
        sw_b <= sw_a;
    end

    wire [1:0] baud_sel_eff = vio_baud_ovr ? vio_baud_sel : sw_b;
    assign active_baud_sel  = baud_sel_eff;

    reg [15:0] inc;
    always @* case (baud_sel_eff)
        2'd0:    inc = INC_115200;
        2'd1:    inc = INC_921600;
        2'd2:    inc = INC_9600;
        default: inc = INC_57600;
    endcase

    wire tick16;
    baud_gen #(.W(16)) u_baud (
        .clk    (clk),
        .rst    (rst),
        .inc    (inc),
        .tick16 (tick16)
    );

    wire [7:0] rx_byte;
    wire       rx_valid, rx_ferr;
    uart_rx u_rx (
        .clk       (clk),
        .rst       (rst),
        .tick16    (tick16),
        .rxd       (uart_rx_pin),
        .data      (rx_byte),
        .valid     (rx_valid),
        .frame_err (rx_ferr)
    );

    wire rxf_full;
    sync_fifo #(.DW(8), .AW(FIFO_AW)) u_rxf (
        .clk     (clk),
        .rst     (rst),
        .wr_en   (rx_valid),
        .wr_data (rx_byte),
        .full    (rxf_full),
        .rd_en   (rx_fifo_rd),
        .rd_data (rx_fifo_data),
        .empty   (rx_fifo_empty)
    );

    wire [7:0] txf_data;
    wire       txf_empty, tx_ready;
    wire       txf_rd = tx_ready & ~txf_empty;

    sync_fifo #(.DW(8), .AW(FIFO_AW)) u_txf (
        .clk     (clk),
        .rst     (rst),
        .wr_en   (tx_fifo_wr),
        .wr_data (tx_fifo_data),
        .full    (tx_fifo_full),
        .rd_en   (txf_rd),
        .rd_data (txf_data),
        .empty   (txf_empty)
    );

    uart_tx u_tx (
        .clk    (clk),
        .rst    (rst),
        .tick16 (tick16),
        .data   (txf_data),
        .valid  (~txf_empty),
        .ready  (tx_ready),
        .txd    (uart_tx_pin)
    );

    uart_pulse_stretch #(.N(26), .CYCLES(LED_STRETCH)) u_ps_err (
        .clk    (clk),
        .rst    (rst),
        .pulse  (rx_ferr | (rx_valid & rxf_full)),
        .active (uart_err_led)
    );

    assign dbg_rx_byte   = rx_byte;
    assign dbg_rx_valid  = rx_valid;
    assign dbg_rx_ferr   = rx_ferr;
    assign dbg_rxf_full  = rxf_full;
    assign dbg_txf_empty = txf_empty;
    assign dbg_tx_ready  = tx_ready;
endmodule
