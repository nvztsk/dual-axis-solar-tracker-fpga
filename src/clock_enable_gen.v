`timescale 1ns / 1ps

// Generates a 1-clock-cycle enable pulse at ~10 Hz (default) from 100 MHz clock
module clock_enable_gen #(
    parameter integer DIVIDER = 10_000_000  // 100 MHz / 10,000,000 = 10 Hz
)(
    input  wire clk,
    input  wire rst,
    output reg  tick
);
    reg [23:0] cnt;

    always @(posedge clk) begin
        if (rst) begin
            cnt  <= 24'd0;
            tick <= 1'b0;
        end else if (cnt >= DIVIDER - 1) begin
            cnt  <= 24'd0;
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 24'd1;
            tick <= 1'b0;
        end
    end
endmodule
