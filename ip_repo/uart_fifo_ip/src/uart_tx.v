`timescale 1ns / 1ps

module uart_tx (
    input  wire       clk,
    input  wire       rst,
    input  wire       tick16,
    input  wire [7:0] data,
    input  wire       valid,
    output wire       ready,
    output wire       txd
);
    reg [9:0] sh;
    reg [3:0] os;
    reg [3:0] nb;
    reg       busy;

    assign ready = ~busy & tick16;
    assign txd   = sh[0];

    always @(posedge clk) begin
        if (rst) begin
            sh   <= 10'h3FF;
            busy <= 1'b0;
            os   <= 4'd0;
            nb   <= 4'd0;
        end else if (!busy) begin
            if (valid && tick16) begin
                sh   <= {1'b1, data, 1'b0};
                busy <= 1'b1;
                os   <= 4'd0;
                nb   <= 4'd0;
            end
        end else if (tick16) begin
            if (os == 4'd15) begin
                os <= 4'd0;
                sh <= {1'b1, sh[9:1]};
                if (nb == 4'd9) busy <= 1'b0;
                else            nb   <= nb + 4'd1;
            end else
                os <= os + 4'd1;
        end
    end
endmodule
