`timescale 1ns / 1ps

module bin2bcd (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire [39:0] bin,
    output wire        dig_valid,
    output wire [3:0]  dig,
    output wire [3:0]  dig_left,
    output wire        dig_last,
    input  wire        dig_ready
);
    localparam S_IDLE = 2'd0, S_CONV = 2'd1, S_SKIP = 2'd2, S_OUT = 2'd3;
    localparam [3:0] MINDIG = 4'd3;

    reg [1:0]  st;
    reg [47:0] bcd;
    reg [39:0] bn;
    reg [5:0]  cnt;
    reg [3:0]  left;

    function [47:0] adj3;
        input [47:0] x;
        integer i;
        begin
            for (i = 0; i < 12; i = i + 1)
                adj3[4*i +: 4] = (x[4*i +: 4] > 4'd4) ? (x[4*i +: 4] + 4'd3)
                                                       :  x[4*i +: 4];
        end
    endfunction

    always @(posedge clk) begin
        if (rst) begin
            st   <= S_IDLE;
            left <= 4'd0;
        end else case (st)
            S_IDLE: if (start) begin
                bcd <= 48'd0;
                bn  <= bin;
                cnt <= 6'd0;
                st  <= S_CONV;
            end

            S_CONV: begin
                {bcd, bn} <= {adj3(bcd), bn} << 1;
                cnt       <= cnt + 6'd1;
                if (cnt == 6'd39) begin
                    left <= 4'd12;
                    st   <= S_SKIP;
                end
            end

            S_SKIP:
                if (bcd[47:44] == 4'd0 && left != MINDIG) begin
                    bcd  <= {bcd[43:0], 4'd0};
                    left <= left - 4'd1;
                end else
                    st <= S_OUT;

            S_OUT: if (dig_ready) begin
                bcd  <= {bcd[43:0], 4'd0};
                left <= left - 4'd1;
                if (left == 4'd1) st <= S_IDLE;
            end
        endcase
    end

    assign dig_valid = (st == S_OUT);
    assign dig       = bcd[47:44];
    assign dig_left  = left;
    assign dig_last  = (left == 4'd1);
endmodule
