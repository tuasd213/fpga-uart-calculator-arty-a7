`timescale 1ns / 1ps

module baud_gen #(
    parameter W = 16
) (
    input  wire         clk,
    input  wire         rst,
    input  wire [W-1:0] inc,
    output reg          tick16
);
    reg  [W-1:0] acc;
    wire [W:0]   sum = {1'b0, acc} + {1'b0, inc};

    always @(posedge clk) begin
        if (rst) begin
            acc    <= {W{1'b0}};
            tick16 <= 1'b0;
        end else begin
            acc    <= sum[W-1:0];
            tick16 <= sum[W];
        end
    end
endmodule
