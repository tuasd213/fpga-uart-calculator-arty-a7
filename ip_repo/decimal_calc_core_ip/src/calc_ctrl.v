`timescale 1ns / 1ps

module calc_ctrl (
    input  wire        clk,
    input  wire        rst,

    input  wire [7:0]  rx_data,
    input  wire        rx_empty,
    output wire        rx_rd,

    input  wire [4:0]  rd_addr,
    output wire [7:0]  rd_data,

    output reg         p_start,
    output wire [5:0]  p_len,
    input  wire        p_done,
    input  wire [1:0]  p_err,

    output reg         a_start,
    input  wire        a_done,
    input  wire        a_div0,

    output reg         f_start,
    output reg  [3:0]  f_kind,
    output reg  [7:0]  f_ch,
    input  wire        f_done,

    output wire        busy,
    output reg         err_led,

    output wire [2:0]  dbg_st,
    output wire [5:0]  dbg_len,
    output wire        dbg_hex
);
    localparam K_ECHO = 4'd0, K_BS = 4'd1, K_CLR = 4'd2, K_RES = 4'd3,
               K_HEX  = 4'd4, K_DIV0 = 4'd5, K_OVF = 4'd6, K_SYN = 4'd7,
               K_BANNER = 4'd8;
    localparam E_NONE = 2'd0, E_OVF = 2'd1, E_SYN = 2'd2;
    localparam S_IDLE = 3'd0, S_ECHO = 3'd1, S_EQ = 3'd2,
               S_PARSE = 3'd3, S_CALC = 3'd4, S_PRINT = 3'd5, S_BOOT = 3'd6;

    reg [2:0] st;
    reg [5:0] len;
    reg       hex;

    (* ram_style = "distributed" *) reg [7:0] ram [0:31];
    assign rd_data = ram[rd_addr];
    assign p_len   = len;

    assign dbg_st  = st;
    assign dbg_len = len;
    assign dbg_hex = hex;

    wire ch_bs   = (rx_data == 8'h08) || (rx_data == 8'h7F);
    wire ch_clr  = (rx_data == 8'h63) || (rx_data == 8'h43);
    wire ch_hex  = (rx_data == 8'h78) || (rx_data == 8'h58);
    wire ch_term = (rx_data == 8'h0D) || (rx_data == 8'h0A) ||
                   (rx_data == 8'h3D) || ch_hex;
    wire ch_prt  = (rx_data >= 8'h20) && (rx_data <= 8'h7E);

    wire take   = (st == S_IDLE) & ~rx_empty;
    wire do_bs  = take & ch_bs & (len != 6'd0);
    wire do_clr = take & ch_clr;
    wire do_ex  = take & ch_term & (len != 6'd0);
    wire do_st  = take & ch_prt & ~ch_clr & ~ch_term & ~len[5];

    assign rx_rd = take;
    assign busy  = (st == S_PARSE) | (st == S_CALC) | (st == S_PRINT);

    always @(posedge clk)
        if (do_st) ram[len[4:0]] <= rx_data;

    always @(posedge clk) begin
        p_start <= 1'b0;
        a_start <= 1'b0;
        f_start <= 1'b0;
        if (rst) begin
            st      <= S_BOOT;
            len     <= 6'd0;
            hex     <= 1'b0;
            err_led <= 1'b0;
            f_kind  <= K_ECHO;
            f_ch    <= 8'd0;
        end else case (st)
            S_BOOT: begin
                f_start <= 1'b1;  f_kind <= K_BANNER;
                st      <= S_ECHO;
            end

            S_IDLE: begin
                if (do_bs) begin
                    len <= len - 6'd1;
                    f_start <= 1'b1;  f_kind <= K_BS;   st <= S_ECHO;
                end else if (do_clr) begin
                    len <= 6'd0;
                    f_start <= 1'b1;  f_kind <= K_CLR;  st <= S_ECHO;
                end else if (do_ex) begin
                    hex     <= ch_hex;
                    err_led <= 1'b0;
                    if (rx_data == 8'h0D || rx_data == 8'h0A) begin
                        p_start <= 1'b1;  st <= S_PARSE;
                    end else begin
                        f_start <= 1'b1;  f_kind <= K_ECHO;  f_ch <= rx_data;
                        st <= S_EQ;
                    end
                end else if (do_st) begin
                    len <= len + 6'd1;
                    f_start <= 1'b1;  f_kind <= K_ECHO;  f_ch <= rx_data;
                    st <= S_ECHO;
                end
            end

            S_ECHO: if (f_done) st <= S_IDLE;

            S_EQ: if (f_done) begin
                p_start <= 1'b1;
                st      <= S_PARSE;
            end

            S_PARSE: if (p_done) begin
                if (p_err != E_NONE) begin
                    err_led <= 1'b1;
                    f_start <= 1'b1;
                    f_kind  <= (p_err == E_OVF) ? K_OVF : K_SYN;
                    st      <= S_PRINT;
                end else begin
                    a_start <= 1'b1;
                    st      <= S_CALC;
                end
            end

            S_CALC: if (a_done) begin
                f_start <= 1'b1;
                if (a_div0) begin
                    err_led <= 1'b1;
                    f_kind  <= K_DIV0;
                end else
                    f_kind  <= hex ? K_HEX : K_RES;
                st <= S_PRINT;
            end

            S_PRINT: if (f_done) begin
                len <= 6'd0;
                st  <= S_IDLE;
            end

            default: st <= S_IDLE;
        endcase
    end
endmodule
