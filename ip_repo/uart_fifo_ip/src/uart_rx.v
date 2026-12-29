`timescale 1ns / 1ps

module uart_rx (
    input  wire       clk,
    input  wire       rst,
    input  wire       tick16,
    input  wire       rxd,
    output wire [7:0] data,
    output reg        valid,
    output reg        frame_err
);
    (* ASYNC_REG = "TRUE" *) reg [1:0] sync = 2'b11;
    reg rx_prev = 1'b1;
    always @(posedge clk) begin
        sync    <= {sync[0], rxd};
        rx_prev <= sync[1];
    end
    wire rx      = sync[1];
    wire rx_fall = rx_prev & ~rx;

    localparam S_IDLE = 2'd0, S_START = 2'd1, S_DATA = 2'd2, S_STOP = 2'd3;

    reg [1:0] st;
    reg [3:0] os;
    reg [2:0] nb;
    reg [7:0] sh;

    assign data = sh;

    always @(posedge clk) begin
        valid     <= 1'b0;
        frame_err <= 1'b0;
        if (rst) begin
            st <= S_IDLE;
            os <= 4'd0;
            nb <= 3'd0;
            sh <= 8'd0;
        end else case (st)
            S_IDLE: if (rx_fall) begin
                st <= S_START;
                os <= 4'd0;
            end

            S_START: if (tick16) begin
                if (os == 4'd7) begin
                    if (!rx) begin
                        st <= S_DATA; os <= 4'd0; nb <= 3'd0;
                    end else
                        st <= S_IDLE;
                end else
                    os <= os + 4'd1;
            end

            S_DATA: if (tick16) begin
                if (os == 4'd15) begin
                    os <= 4'd0;
                    sh <= {rx, sh[7:1]};
                    nb <= nb + 3'd1;
                    if (nb == 3'd7) st <= S_STOP;
                end else
                    os <= os + 4'd1;
            end

            S_STOP: if (tick16) begin
                if (os == 4'd15) begin
                    st <= S_IDLE;
                    if (rx) valid <= 1'b1;
                    else    frame_err <= 1'b1;
                end else
                    os <= os + 4'd1;
            end
        endcase
    end
endmodule
