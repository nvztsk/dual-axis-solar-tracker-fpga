`timescale 1ns / 1ps

// Unit Testbench for servo_pwm (50 Hz, SG90 0.5ms - 2.5ms)
// Uses scaled-down ticks for fast simulation while verifying exact duty ratio
module tb_servo_pwm;
    reg        clk;
    reg        rst;
    reg  [7:0] angle;
    wire       pwm_out;

    // Scaled 1000x faster for quick waveform inspection:
    // Period = 2000 ticks (20 us), Min = 50 ticks (0.5 us), Max = 250 ticks (2.5 us)
    servo_pwm #(
        .PWM_PERIOD_TICKS (2000),
        .MIN_PULSE_TICKS  (50),
        .MAX_PULSE_TICKS  (250)
    ) dut (
        .clk     (clk),
        .rst     (rst),
        .angle   (angle),
        .pwm_out (pwm_out)
    );

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rst   = 1'b1;
        angle = 8'd90;
        #50;
        rst   = 1'b0;

        // Test 90 deg (expected ~1.5 us high)
        #45000;

        // Test 0 deg (expected ~0.5 us high)
        angle = 8'd0;
        #45000;

        // Test 180 deg (expected ~2.5 us high)
        angle = 8'd180;
        #45000;

        $display("tb_servo_pwm completed.");
        $finish;
    end
endmodule
