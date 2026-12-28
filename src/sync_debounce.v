`timescale 1ns / 1ps

// 2-FF synchronizer + counter-based debouncer
module sync_debounce #(
    parameter integer DEBOUNCE_LIMIT = 1_000_000  // 10 ms at 100 MHz
)(
    input  wire clk,
    input  wire rst,
    input  wire din,
    output reg  dout
);
    reg sync_0, sync_1;
    reg [22:0] cnt;

    always @(posedge clk) begin
        if (rst) begin
            sync_0 <= 1'b0;
            sync_1 <= 1'b0;
            cnt    <= 23'd0;
            dout   <= 1'b0;
        end else begin
            sync_0 <= din;
            sync_1 <= sync_0;

            if (sync_1 == dout) begin
                cnt <= 23'd0;
            end else begin
                if (cnt >= DEBOUNCE_LIMIT - 1) begin
                    dout <= sync_1;
                    cnt  <= 23'd0;
                end else begin
                    cnt <= cnt + 23'd1;
                end
            end
        end
    end
endmodule
