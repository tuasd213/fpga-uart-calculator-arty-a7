`timescale 1ns / 1ps

module expr_parser (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire [5:0]  len,
    output wire [4:0]  addr,
    input  wire [7:0]  ch,
    output reg         done,
    output reg  [1:0]  err,
    output reg  [2:0]  op,
    output reg         a_neg,
    output reg  [23:0] a_mag,
    output reg         b_neg,
    output reg  [23:0] b_mag,
    output wire [2:0]  dbg_st
);
    localparam E_NONE = 2'd0, E_OVF = 2'd1, E_SYN = 2'd2;
    localparam OP_ADD = 3'd0, OP_SUB = 3'd1, OP_MUL = 3'd2, OP_DIV = 3'd3, OP_MOD = 3'd4;
    localparam S_IDLE = 3'd0, S_SIGN = 3'd1, S_NEED = 3'd2, S_INT = 3'd3, S_FRAC = 3'd4;
    localparam [23:0] MAXV = 24'd9_999_999;

    reg [2:0]  st;
    reg [5:0]  ptr;
    reg        ph;
    reg        neg;
    reg [23:0] mag;
    reg [1:0]  fd;
    reg        nd;
    reg        rnd;

    assign addr   = ptr[4:0];
    assign dbg_st = st;
    wire eol      = (ptr == len);

    wire       is_dig = (ch[7:4] == 4'h3) && (ch[3:0] <= 4'd9);
    wire [3:0] dv     = ch[3:0];
    wire       is_pt  = (ch == 8'h2E) || (ch == 8'h2C);
    reg        is_op;
    reg  [2:0] opc;
    always @* begin
        is_op = 1'b1;
        opc   = OP_ADD;
        case (ch)
            8'h2B:   opc = OP_ADD;
            8'h2D:   opc = OP_SUB;
            8'h2A:   opc = OP_MUL;
            8'h2F:   opc = OP_DIV;
            8'h25:   opc = OP_MOD;
            default: is_op = 1'b0;
        endcase
    end

    wire [23:0] mag_nx  = (mag << 3) + (mag << 1) + {20'd0, dv};
    wire [23:0] mag100  = (mag << 6) + (mag << 5) + (mag << 2);
    wire [7:0]  dv10    = {1'b0, dv, 3'b000} + {3'b000, dv, 1'b0};
    wire [23:0] mag_r   = mag + {23'd0, rnd};
    wire        frac_ov = rnd & (mag == MAXV);

    task fail;
        input [1:0] e;
        begin
            err  <= e;
            done <= 1'b1;
            st   <= S_IDLE;
        end
    endtask

    always @(posedge clk) begin
        done <= 1'b0;
        if (rst) begin
            st    <= S_IDLE;
            err   <= E_NONE;
            op    <= OP_ADD;
            a_neg <= 1'b0;
            a_mag <= 24'd0;
            b_neg <= 1'b0;
            b_mag <= 24'd0;
        end else case (st)
            S_IDLE: if (start) begin
                ptr <= 6'd0;  ph <= 1'b0;  neg <= 1'b0;  mag <= 24'd0;
                fd  <= 2'd0;  nd <= 1'b0;  rnd <= 1'b0;
                err <= E_NONE;
                st  <= S_SIGN;
            end

            S_SIGN: begin
                if (!eol && ch == 8'h2D) begin
                    neg <= 1'b1;  ptr <= ptr + 6'd1;  st <= S_NEED;
                end else if (!eol && is_dig) begin
                    mag <= {20'd0, dv};  nd <= 1'b1;
                    ptr <= ptr + 6'd1;   st <= S_INT;
                end else if (!eol && is_pt) begin
                    mag <= 24'd0;  nd <= 1'b0;  fd <= 2'd0;  rnd <= 1'b0;
                    ptr <= ptr + 6'd1;  st <= S_FRAC;
                end else
                    fail(E_SYN);
            end

            S_NEED: begin
                if (!eol && is_dig) begin
                    mag <= {20'd0, dv};  nd <= 1'b1;
                    ptr <= ptr + 6'd1;   st <= S_INT;
                end else if (!eol && is_pt) begin
                    mag <= 24'd0;  nd <= 1'b0;  fd <= 2'd0;  rnd <= 1'b0;
                    ptr <= ptr + 6'd1;  st <= S_FRAC;
                end else
                    fail(E_SYN);
            end

            S_INT: begin
                if (!eol && is_dig) begin
                    if (mag > 24'd9999) fail(E_OVF);
                    else begin mag <= mag_nx;  ptr <= ptr + 6'd1; end
                end else if (!eol && is_pt) begin
                    mag <= mag100;  fd <= 2'd0;  rnd <= 1'b0;
                    ptr <= ptr + 6'd1;  st <= S_FRAC;
                end else if (!ph && !eol && is_op) begin
                    a_neg <= neg;  a_mag <= mag100;  op <= opc;
                    ph <= 1'b1;  neg <= 1'b0;  mag <= 24'd0;
                    fd <= 2'd0;  nd <= 1'b0;  rnd <= 1'b0;
                    ptr <= ptr + 6'd1;  st <= S_SIGN;
                end else if (ph && eol) begin
                    b_neg <= neg;  b_mag <= mag100;
                    done <= 1'b1;  st <= S_IDLE;
                end else
                    fail(E_SYN);
            end

            S_FRAC: begin
                if (!eol && is_dig) begin
                    nd  <= 1'b1;
                    ptr <= ptr + 6'd1;
                    case (fd)
                        2'd0:    begin mag <= mag + {16'd0, dv10};  fd <= 2'd1; end
                        2'd1:    begin mag <= mag + {20'd0, dv};    fd <= 2'd2; end
                        2'd2:    begin rnd <= (dv >= 4'd5);         fd <= 2'd3; end
                        default: ;
                    endcase
                end else if (!ph && !eol && is_op && nd) begin
                    if (frac_ov) fail(E_OVF);
                    else begin
                        a_neg <= neg;  a_mag <= mag_r;  op <= opc;
                        ph <= 1'b1;  neg <= 1'b0;  mag <= 24'd0;
                        fd <= 2'd0;  nd <= 1'b0;  rnd <= 1'b0;
                        ptr <= ptr + 6'd1;  st <= S_SIGN;
                    end
                end else if (ph && eol && nd) begin
                    if (frac_ov) fail(E_OVF);
                    else begin
                        b_neg <= neg;  b_mag <= mag_r;
                        done <= 1'b1;  st <= S_IDLE;
                    end
                end else
                    fail(E_SYN);
            end

            default: st <= S_IDLE;
        endcase
    end
endmodule
