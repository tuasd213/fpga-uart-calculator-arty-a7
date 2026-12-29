module reset_sync (
    input wire clk,
    input wire arst,
    output wire rst
);

    (* ASYNC_REG = "TRUE" *) reg [1:0] sync_ff = 2'b11;

    always @(posedge clk or posedge arst) begin
        if (arst)
            sync_ff <= 2'b11;
        else
            sync_ff <= {sync_ff[0], 1'b0};
    end

    assign rst = sync_ff[1];

endmodule
