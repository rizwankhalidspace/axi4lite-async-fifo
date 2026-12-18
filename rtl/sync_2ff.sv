`timescale 1ns/1ps

module sync_2ff #(
    parameter int WIDTH = 5
) (
    input  logic             clk,
    input  logic             rst_n,
    input  logic [WIDTH-1:0] din,
    output logic [WIDTH-1:0] dout
);
    (* ASYNC_REG = "TRUE" *) logic [WIDTH-1:0] sync_q1;
    (* ASYNC_REG = "TRUE" *) logic [WIDTH-1:0] sync_q2;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_q1 <= '0;
            sync_q2 <= '0;
        end else begin
            sync_q1 <= din;
            sync_q2 <= sync_q1;
        end
    end

    assign dout = sync_q2;
endmodule
