`timescale 1ns / 1ps

module alu (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire [2:0]  op,
    input  wire        a_neg,
    input  wire [23:0] a_mag,
    input  wire        b_neg,
    input  wire [23:0] b_mag,
    output reg         done,
    output reg         div0,
    output reg         res_neg,
    output wire [39:0] res_mag,
    output wire [2:0]  dbg_st
);
    localparam OP_ADD = 3'd0, OP_SUB = 3'd1, OP_MUL = 3'd2, OP_DIV = 3'd3, OP_MOD = 3'd4;
    localparam S_IDLE = 3'd0, S_MUL = 3'd1, S_DIV = 3'd2,
               S_RND  = 3'd3, S_FIN = 3'd4, S_SGN = 3'd5;

    reg [2:0]  st;
    reg [47:0] x;
    reg [23:0] h;
    reg [23:0] d;
    reg [5:0]  cnt;
    reg        neg_r, is_mod, rnd_en, rup;

    assign res_mag = x[39:0];
    assign dbg_st  = st;

    wire        b_eff = b_neg ^ (op == OP_SUB);
    wire        same  = (a_neg == b_eff);
    wire [24:0] s_sum = {1'b0, a_mag} + {1'b0, b_mag};
    wire [24:0] s_ab  = {1'b0, a_mag} - {1'b0, b_mag};
    wire [24:0] s_ba  = {1'b0, b_mag} - {1'b0, a_mag};
    wire        a_ge  = ~s_ab[24];
    wire [24:0] as_mag = same ? s_sum : (a_ge ? s_ab : s_ba);
    wire        as_neg = same ? a_neg : (a_ge ? a_neg : b_eff);

    wire [30:0] a100 = ({7'd0, a_mag} << 6) + ({7'd0, a_mag} << 5) + ({7'd0, a_mag} << 2);
    wire [24:0] ms   = {1'b0, x[47:24]} + (x[0] ? {1'b0, d} : 25'd0);

    wire [24:0] t    = {h, x[47]};
    wire [25:0] df   = {1'b0, t} - {2'b00, d};
    wire        ge   = ~df[25];

    wire        ge2  = ({h, 1'b0} >= {1'b0, d});

    always @(posedge clk) begin
        done <= 1'b0;
        if (rst) begin
            st      <= S_IDLE;
            div0    <= 1'b0;
            res_neg <= 1'b0;
            x       <= 48'd0;
        end else case (st)
            S_IDLE: if (start) begin
                div0 <= 1'b0;
                case (op)
                    OP_ADD, OP_SUB: begin
                        x     <= {23'd0, as_mag};
                        neg_r <= as_neg;
                        st    <= S_SGN;
                    end
                    OP_MUL: begin
                        x     <= {24'd0, b_mag};
                        d     <= a_mag;
                        neg_r <= a_neg ^ b_neg;
                        cnt   <= 6'd0;
                        st    <= S_MUL;
                    end
                    default: begin
                        if (b_mag == 24'd0) begin
                            div0 <= 1'b1;
                            done <= 1'b1;
                        end else begin
                            x      <= (op == OP_DIV) ? {17'd0, a100} : {24'd0, a_mag};
                            d      <= b_mag;
                            h      <= 24'd0;
                            cnt    <= 6'd0;
                            neg_r  <= (op == OP_MOD) ? a_neg : (a_neg ^ b_neg);
                            is_mod <= (op == OP_MOD);
                            rnd_en <= (op == OP_DIV);
                            st     <= S_DIV;
                        end
                    end
                endcase
            end

            S_MUL: begin
                x   <= {ms, x[23:1]};
                cnt <= cnt + 6'd1;
                if (cnt == 6'd23) begin
                    d      <= 24'd100;
                    h      <= 24'd0;
                    cnt    <= 6'd0;
                    is_mod <= 1'b0;
                    rnd_en <= 1'b1;
                    st     <= S_DIV;
                end
            end

            S_DIV: begin
                h   <= ge ? df[23:0] : t[23:0];
                x   <= {x[46:0], ge};
                cnt <= cnt + 6'd1;
                if (cnt == 6'd47) st <= S_RND;
            end

            S_RND: begin
                rup <= rnd_en & ge2;
                st  <= S_FIN;
            end

            S_FIN: begin
                x  <= is_mod ? {24'd0, h} : {8'd0, x[39:0] + {39'd0, rup}};
                st <= S_SGN;
            end

            S_SGN: begin
                res_neg <= neg_r & (|x[39:0]);
                done    <= 1'b1;
                st      <= S_IDLE;
            end

            default: st <= S_IDLE;
        endcase
    end
endmodule
