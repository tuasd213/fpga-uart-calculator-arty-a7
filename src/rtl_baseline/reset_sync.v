module reset_sync (
    input  wire clk,
    input  wire arst,
    output wire rst
);
    (* ASYNC_REG = "TRUE" *) reg [1:0] sr = 2'b11;

    always @(posedge clk or posedge arst) begin
        if (arst) sr <= 2'b11;
        else      sr <= {sr[0], 1'b0};
    end

    assign rst = sr[1];
endmodule
