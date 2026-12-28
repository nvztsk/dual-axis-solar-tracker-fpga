`timescale 1ns / 1ps

// 8-bit saturating Up/Down angle counter with home (90 deg) load
module axis_counter #(
    parameter [7:0] MIN_ANGLE  = 8'd0,
    parameter [7:0] MAX_ANGLE  = 8'd180,
    parameter [7:0] HOME_ANGLE = 8'd90
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       home_en,   // Load HOME_ANGLE when in IDLE
    input  wire       step_en,   // Active in AUTO_TRACK or MANUAL
    input  wire       step_tick, // ~25 Hz enable pulse
    input  wire       inc,
    input  wire       dec,
    output reg  [7:0] angle
);
    always @(posedge clk) begin
        if (rst || home_en) begin
            angle <= HOME_ANGLE;
        end else if (step_en && step_tick) begin
            if (inc && !dec) begin
                if (angle < MAX_ANGLE)
                    angle <= angle + 8'd1;
            end else if (dec && !inc) begin
                if (angle > MIN_ANGLE)
                    angle <= angle - 8'd1;
            end
        end
    end
endmodule
