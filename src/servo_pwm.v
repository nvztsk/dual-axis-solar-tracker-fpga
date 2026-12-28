`timescale 1ns / 1ps

// 50 Hz (20 ms) Servo PWM Generator
// Default configured for SG90: 0.5 ms (0 deg) .. 1.5 ms (90 deg) .. 2.5 ms (180 deg)
// For standard 1.0 ms .. 2.0 ms servos, set MIN_PULSE_TICKS = 100_000, MAX_PULSE_TICKS = 200_000
module servo_pwm #(
    parameter integer PWM_PERIOD_TICKS = 2_000_000,  // 20 ms at 100 MHz
    parameter integer MIN_PULSE_TICKS  = 50_000,     // 0.5 ms (0 deg)
    parameter integer MAX_PULSE_TICKS  = 250_000     // 2.5 ms (180 deg)
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] angle,  // 0..180
    output reg        pwm_out
);
    localparam integer TICKS_PER_DEG = (MAX_PULSE_TICKS - MIN_PULSE_TICKS) / 180;

    reg [20:0] period_cnt;
    reg [20:0] pulse_width;

    // Update pulse width safely at the start of each 20 ms period to prevent glitches
    always @(posedge clk) begin
        if (rst) begin
            period_cnt  <= 21'd0;
            pulse_width <= MIN_PULSE_TICKS + (90 * TICKS_PER_DEG);
            pwm_out     <= 1'b0;
        end else begin
            if (period_cnt >= PWM_PERIOD_TICKS - 1) begin
                period_cnt  <= 21'd0;
                pulse_width <= MIN_PULSE_TICKS + (angle * TICKS_PER_DEG);
            end else begin
                period_cnt <= period_cnt + 21'd1;
            end

            pwm_out <= (period_cnt < pulse_width);
        end
    end
endmodule
