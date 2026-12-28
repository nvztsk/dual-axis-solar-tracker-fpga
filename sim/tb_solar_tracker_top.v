`timescale 1ns / 1ps

// Full System Testbench: IDLE, AUTO_TRACK, AUTO_LOCK, MANUAL, and Reset
module tb_solar_tracker_top;
    reg        clk;
    reg        btn_c;
    reg        btn_u, btn_d, btn_l, btn_r;
    reg  [1:0] sw;
    reg        ldr_tr, ldr_tl, ldr_br, ldr_bl;
    wire       pwm_az, pwm_el;
    wire [5:0] led;
    wire [6:0] seg;
    wire [3:0] an;
    wire       lcd_rs, lcd_e;
    wire [3:0] lcd_d;

    // Fast simulation parameters
    solar_tracker_top #(
        .LDR_ACTIVE_LOW   (1'b0),
        .MIN_PULSE_TICKS  (50),
        .MAX_PULSE_TICKS  (250),
        .DEBOUNCE_LIMIT     (4),
        .LDR_DEBOUNCE_LIMIT (4),
        .STEP_DIVIDER       (20),
        .PWM_PERIOD_TICKS (2000)
    ) dut (
        .clk    (clk),
        .btn_c  (btn_c),
        .btn_u  (btn_u),
        .btn_d  (btn_d),
        .btn_l  (btn_l),
        .btn_r  (btn_r),
        .sw     (sw),
        .ldr_tr (ldr_tr),
        .ldr_tl (ldr_tl),
        .ldr_br (ldr_br),
        .ldr_bl (ldr_bl),
        .pwm_az (pwm_az),
        .pwm_el (pwm_el),
        .led    (led),
        .seg    (seg),
        .an     (an),
        .lcd_rs (lcd_rs),
        .lcd_e  (lcd_e),
        .lcd_d  (lcd_d)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        // Init
        btn_c = 1'b1;
        btn_u = 1'b0; btn_d = 1'b0; btn_l = 1'b0; btn_r = 1'b0;
        sw    = 2'b00; // IDLE
        ldr_tr = 1'b0; ldr_tl = 1'b0; ldr_br = 1'b0; ldr_bl = 1'b0;

        #100;
        btn_c = 1'b0;
        #200;

        // 1) AUTO_TRACK: Light on Top-Left (TL=1, others=0) -> El Up, Az Left
        sw = 2'b10; // SW1=1 (Active), SW0=0 (Auto)
        ldr_tl = 1'b1;
        #2000;

        // 2) AUTO_LOCK: All balanced (all 1) -> FSM goes to 10 (AUTO_LOCK)
        ldr_tr = 1'b1; ldr_br = 1'b1; ldr_bl = 1'b1;
        #1000;

        // 3) MANUAL: SW1=1, SW0=1 -> Press Down and Right
        sw = 2'b11;
        btn_d = 1'b1;
        btn_r = 1'b1;
        #2000;

        // Opposite buttons together -> should hold still
        btn_u = 1'b1;
        #1000;
        btn_u = 1'b0; btn_d = 1'b0; btn_r = 1'b0;

        // 4) Return to IDLE (SW1=0) -> Servos return to 90 deg
        sw = 2'b00;
        #1000;

        $display("tb_solar_tracker_top completed.");
        $finish;
    end
endmodule
