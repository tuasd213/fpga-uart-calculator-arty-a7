`timescale 1ns / 1ps

module resp_fmt #(
    parameter [7:0] DEC_CHAR = 8'h2E
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire [3:0]  kind,
    input  wire [7:0]  ch,
    input  wire        neg,
    input  wire [39:0] mag,
    input  wire        dec_char_comma,
    output reg         done,
    output reg         tx_wr,
    output reg  [7:0]  tx_data,
    input  wire        tx_full
);
    localparam K_ECHO = 4'd0, K_BS  = 4'd1, K_CLR  = 4'd2, K_RES = 4'd3,
               K_HEX  = 4'd4, K_DIV0 = 4'd5, K_OVF = 4'd6, K_SYN = 4'd7,
               K_BANNER = 4'd8;
    localparam S_IDLE = 3'd0, S_STR = 3'd1, S_SIGN = 3'd2, S_NUM = 3'd3, S_HEX = 3'd4;
    localparam PH_PRE = 2'd0, PH_BODY = 2'd1, PH_POST = 2'd2;

    wire [8*9-1:0]  w_div0 = "ERR: DIV0";
    wire [8*8-1:0]  w_ovf  = "ERR: OVF";
    wire [8*11-1:0] w_syn  = "ERR: SYNTAX";
    wire [8*10-1:0] w_ban  = "CALC READY";

    reg [2:0] st;
    reg [1:0] phase;
    reg [3:0] idx;
    reg [3:0] k;
    reg [7:0] c;
    reg       pt_done;

    wire       dig_valid, dig_last;
    wire [3:0] dig, dig_left;
    wire       need_pt   = dig_valid & (dig_left == 4'd2) & ~pt_done;
    wire       dig_ready = (st == S_NUM) & ~tx_full & ~need_pt;
    wire       b2b_start = (st == S_IDLE) & start & (kind == K_RES);
    wire [7:0] active_dec_char = dec_char_comma ? 8'h2C : DEC_CHAR;

    bin2bcd u_b2b (
        .clk(clk), .rst(rst), .start(b2b_start), .bin(mag),
        .dig_valid(dig_valid), .dig(dig), .dig_left(dig_left),
        .dig_last(dig_last), .dig_ready(dig_ready)
    );

    reg [7:0] s_byte;
    reg [3:0] s_len;
    always @* begin
        s_byte = 8'h00;
        s_len  = 4'd2;
        if (phase != PH_BODY) begin
            s_byte = idx[0] ? 8'h0A : 8'h0D;
        end else begin
            case (k)
                K_ECHO:   begin s_byte = c;                                  s_len = 4'd1;  end
                K_BS:     begin s_byte = (idx == 4'd1) ? 8'h20 : 8'h08;      s_len = 4'd3;  end
                K_CLR:    begin s_byte = idx[0] ? 8'h0A : 8'h0D;                            end
                K_DIV0:   begin s_byte = w_div0[8*(8-idx)  +: 8];            s_len = 4'd9;  end
                K_OVF:    begin s_byte = w_ovf [8*(7-idx)  +: 8];            s_len = 4'd8;  end
                K_SYN:    begin s_byte = w_syn [8*(10-idx) +: 8];            s_len = 4'd11; end
                K_BANNER: begin s_byte = w_ban [8*(9-idx)  +: 8];            s_len = 4'd10; end
                default: ;
            endcase
        end
    end
    wire last = (idx == s_len - 4'd1);

    wire [5:0] sh  = 6'd44 - {idx, 2'b00};
    wire [3:0] nib = mag[sh +: 4];
    reg  [7:0] hex_byte;
    always @* begin
        if      (idx == 4'd0) hex_byte = 8'h30;
        else if (idx == 4'd1) hex_byte = 8'h78;
        else                  hex_byte = (nib < 4'd10) ? (8'h30 + nib)
                                                       : (8'h37 + nib);
    end

    always @(posedge clk) begin
        done <= 1'b0;
        if (rst) begin
            st      <= S_IDLE;
            phase   <= PH_PRE;
            idx     <= 4'd0;
            pt_done <= 1'b0;
        end else case (st)
            S_IDLE: if (start) begin
                k       <= kind;
                c       <= ch;
                idx     <= 4'd0;
                pt_done <= 1'b0;
                phase   <= (kind >= K_RES) ? PH_PRE : PH_BODY;
                st      <= S_STR;
            end

            S_STR: if (!tx_full) begin
                if (last) begin
                    idx <= 4'd0;
                    case (phase)
                        PH_PRE: begin
                            phase <= PH_BODY;
                            if (k == K_RES)      st <= neg ? S_SIGN : S_NUM;
                            else if (k == K_HEX) st <= neg ? S_SIGN : S_HEX;
                        end
                        PH_BODY: begin
                            if (k >= K_RES) phase <= PH_POST;
                            else begin st <= S_IDLE; done <= 1'b1; end
                        end
                        default: begin st <= S_IDLE; done <= 1'b1; end
                    endcase
                end else
                    idx <= idx + 4'd1;
            end

            S_SIGN: if (!tx_full) st <= (k == K_RES) ? S_NUM : S_HEX;

            S_NUM: begin
                if (need_pt && !tx_full) pt_done <= 1'b1;
                if (dig_valid && !tx_full && dig_last) begin
                    phase <= PH_POST;  idx <= 4'd0;  st <= S_STR;
                end
            end

            S_HEX: if (!tx_full) begin
                if (idx == 4'd11) begin phase <= PH_POST; idx <= 4'd0; st <= S_STR; end
                else idx <= idx + 4'd1;
            end

            default: st <= S_IDLE;
        endcase
    end

    always @* begin
        tx_wr   = 1'b0;
        tx_data = s_byte;
        case (st)
            S_STR:  tx_wr = ~tx_full;
            S_SIGN: begin tx_wr = ~tx_full;              tx_data = 8'h2D;            end
            S_NUM:  begin tx_wr = dig_valid & ~tx_full;
                          tx_data = need_pt ? active_dec_char : {4'h3, dig};         end
            S_HEX:  begin tx_wr = ~tx_full;              tx_data = hex_byte;         end
            default: ;
        endcase
    end
endmodule
