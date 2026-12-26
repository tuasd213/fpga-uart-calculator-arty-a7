`timescale 1ns / 1ps

module calc_pulse_stretch #(
    parameter N      = 26,
    parameter CYCLES = 5_000_000
) (
    input  wire clk,
    input  wire rst,
    input  wire pulse,
    output wire active
);
    reg [N-1:0] cnt;
    assign active = (cnt != {N{1'b0}});

    always @(posedge clk) begin
        if (rst)         cnt <= {N{1'b0}};
        else if (pulse)  cnt <= CYCLES[N-1:0];
        else if (active) cnt <= cnt - 1'b1;
    end
endmodule
