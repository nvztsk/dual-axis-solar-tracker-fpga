`timescale 1ns / 1ps

// Top-Level Module: Dual-Axis Solar Tracking System (Basys 3 FPGA)
module solar_tracker_top #(
    // =========================================================================
    // KULLANICI AYARLARI (Tek satirdan degistirebilirsiniz)
    // =========================================================================
    // LDR modulu isik gorunce 0 veriyorsa 1'b1, isik gorunce 1 veriyorsa 1'b0 yapin:
    parameter        LDR_ACTIVE_LOW   = 1'b0,

    // Servo mekanik montaj yonune gore eksen tersleme (ters donen ekseni 1'b1 yapin):
    parameter        INVERT_AZ        = 1'b0,  // Yatay (Sag-Sol) eksen
    parameter        INVERT_EL        = 1'b0,  // Dikey (Yukari-Asagi) eksen

    // SG90 servo PWM araligi (100 MHz saatte):
    //   0.6 ms - 2.4 ms (SG90 mekanik uclara dayanmadan sessiz 0-180) -> 60_000 / 240_000
    //   1.0 ms - 2.0 ms (standart dar aralik)                          -> 100_000 / 200_000
    parameter integer MIN_PULSE_TICKS  = 60_000,
    parameter integer MAX_PULSE_TICKS  = 240_000,

    // Filtre & hiz ayarlari (simulasyon icin testbench'ten override edilebilir):
    parameter integer DEBOUNCE_LIMIT     = 1_000_000,   // 10 ms (buton/switch)
    parameter integer LDR_DEBOUNCE_LIMIT = 5_000_000,   // 50 ms (LDR parazit/titreme filtresi)
    parameter integer STEP_DIVIDER       = 2_000_000,   // 50 Hz (her 20 ms PWM karesinde 1 deg - dur-kalksiz akici)
    parameter integer PWM_PERIOD_TICKS   = 2_000_000    // 50 Hz (20 ms) @ 100 MHz
)(
    input  wire       clk,     // 100 MHz Basys 3 clock (W5)
    input  wire       btn_c,   // BTNC: Reset -> 90 deg home
    input  wire       btn_u,   // BTNU: Manual Up
    input  wire       btn_d,   // BTND: Manual Down
    input  wire       btn_l,   // BTNL: Manual Left
    input  wire       btn_r,   // BTNR: Manual Right
    input  wire [1:0] sw,      // sw[1]=Enable (0:IDLE, 1:Active), sw[0]=Mode (0:Auto, 1:Manual)
    input  wire       ldr_tr,  // JA1: Sag Ust LDR
    input  wire       ldr_tl,  // JA2: Sol Ust LDR
    input  wire       ldr_br,  // JA3: Sag Alt LDR
    input  wire       ldr_bl,  // JA4: Sol Alt LDR
    output wire       pwm_az,  // JB1: Yatay (Azimuth) Servo PWM (0-180 deg)
    output wire       pwm_el,  // JB2: Dikey (Elevation) Servo PWM (15-165 deg)
    output wire [5:0] led,     // led[3:0]: LDR durumu (TR,TL,BR,BL), led[5:4]: FSM state
    output wire [6:0] seg,     // Basys 3 7-segment katotlari {g..a} (active-low)
    output wire [3:0] an,      // Basys 3 7-segment anotlari {an3..an0} (active-low)
    output wire       lcd_rs,  // JC1: LCD Pin 4 (RS)
    output wire       lcd_e,   // JC2: LCD Pin 6 (E)
    output wire [3:0] lcd_d    // JC3,JC4,JC7,JC8: LCD Pins 11..14 ({D7,D6,D5,D4})
);
    // Reset synchronizer (active-high)
    reg rst_s0, rst_s1;
    always @(posedge clk) begin
        rst_s0 <= btn_c;
        rst_s1 <= rst_s0;
    end
    wire rst = rst_s1;

    // Debounced buttons & switches
    wire db_btn_u, db_btn_d, db_btn_l, db_btn_r;
    wire db_sw_mode, db_sw_en;

    sync_debounce #(.DEBOUNCE_LIMIT(DEBOUNCE_LIMIT)) u_db_u    (.clk(clk), .rst(rst), .din(btn_u), .dout(db_btn_u));
    sync_debounce #(.DEBOUNCE_LIMIT(DEBOUNCE_LIMIT)) u_db_d    (.clk(clk), .rst(rst), .din(btn_d), .dout(db_btn_d));
    sync_debounce #(.DEBOUNCE_LIMIT(DEBOUNCE_LIMIT)) u_db_l    (.clk(clk), .rst(rst), .din(btn_l), .dout(db_btn_l));
    sync_debounce #(.DEBOUNCE_LIMIT(DEBOUNCE_LIMIT)) u_db_r    (.clk(clk), .rst(rst), .din(btn_r), .dout(db_btn_r));
    sync_debounce #(.DEBOUNCE_LIMIT(DEBOUNCE_LIMIT)) u_db_sw0  (.clk(clk), .rst(rst), .din(sw[0]), .dout(db_sw_mode));
    sync_debounce #(.DEBOUNCE_LIMIT(DEBOUNCE_LIMIT)) u_db_sw1  (.clk(clk), .rst(rst), .din(sw[1]), .dout(db_sw_en));

    // Debounced LDRs (50 ms filter to suppress 50 Hz light flicker) + polarity normalization
    wire db_ldr_tr, db_ldr_tl, db_ldr_br, db_ldr_bl;
    sync_debounce #(.DEBOUNCE_LIMIT(LDR_DEBOUNCE_LIMIT)) u_db_tr (.clk(clk), .rst(rst), .din(ldr_tr), .dout(db_ldr_tr));
    sync_debounce #(.DEBOUNCE_LIMIT(LDR_DEBOUNCE_LIMIT)) u_db_tl (.clk(clk), .rst(rst), .din(ldr_tl), .dout(db_ldr_tl));
    sync_debounce #(.DEBOUNCE_LIMIT(LDR_DEBOUNCE_LIMIT)) u_db_br (.clk(clk), .rst(rst), .din(ldr_br), .dout(db_ldr_br));
    sync_debounce #(.DEBOUNCE_LIMIT(LDR_DEBOUNCE_LIMIT)) u_db_bl (.clk(clk), .rst(rst), .din(ldr_bl), .dout(db_ldr_bl));

    wire light_tr = LDR_ACTIVE_LOW ? ~db_ldr_tr : db_ldr_tr;
    wire light_tl = LDR_ACTIVE_LOW ? ~db_ldr_tl : db_ldr_tl;
    wire light_br = LDR_ACTIVE_LOW ? ~db_ldr_br : db_ldr_br;
    wire light_bl = LDR_ACTIVE_LOW ? ~db_ldr_bl : db_ldr_bl;

    // 25 Hz step tick
    wire step_tick;
    clock_enable_gen #(
        .DIVIDER(STEP_DIVIDER)
    ) u_step_gen (
        .clk  (clk),
        .rst  (rst),
        .tick (step_tick)
    );

    // Direction logic & Mode MUX
    wire inc_el, dec_el, inc_az, dec_az, all_eq;
    direction_logic u_dir (
        .sw_mode (db_sw_mode),
        .ldr_tr  (light_tr),
        .ldr_tl  (light_tl),
        .ldr_br  (light_br),
        .ldr_bl  (light_bl),
        .btn_u   (db_btn_u),
        .btn_d   (db_btn_d),
        .btn_l   (db_btn_l),
        .btn_r   (db_btn_r),
        .inc_el  (inc_el),
        .dec_el  (dec_el),
        .inc_az  (inc_az),
        .dec_az  (dec_az),
        .all_eq  (all_eq)
    );

    // Control FSM
    wire [1:0] fsm_state;
    wire home_en, step_en;
    control_fsm u_fsm (
        .clk     (clk),
        .rst     (rst),
        .sw_en   (db_sw_en),
        .sw_mode (db_sw_mode),
        .all_eq  (all_eq),
        .state   (fsm_state),
        .home_en (home_en),
        .step_en (step_en)
    );

    // Angle Counters: Azimuth (0-180 deg), Elevation (15-165 deg)
    wire az_inc_cmd = INVERT_AZ ? dec_az : inc_az;
    wire az_dec_cmd = INVERT_AZ ? inc_az : dec_az;
    wire el_inc_cmd = INVERT_EL ? dec_el : inc_el;
    wire el_dec_cmd = INVERT_EL ? inc_el : dec_el;

    wire [7:0] angle_az, angle_el;
    axis_counter #(
        .MIN_ANGLE  (8'd0),
        .MAX_ANGLE  (8'd180),
        .HOME_ANGLE (8'd90)
    ) u_cnt_az (
        .clk       (clk),
        .rst       (rst),
        .home_en   (home_en),
        .step_en   (step_en),
        .step_tick (step_tick),
        .inc       (az_inc_cmd),
        .dec       (az_dec_cmd),
        .angle     (angle_az)
    );

    axis_counter #(
        .MIN_ANGLE  (8'd15),
        .MAX_ANGLE  (8'd165),
        .HOME_ANGLE (8'd90)
    ) u_cnt_el (
        .clk       (clk),
        .rst       (rst),
        .home_en   (home_en),
        .step_en   (step_en),
        .step_tick (step_tick),
        .inc       (el_inc_cmd),
        .dec       (el_dec_cmd),
        .angle     (angle_el)
    );

    // 50 Hz Servo PWM Generators
    servo_pwm #(
        .PWM_PERIOD_TICKS (PWM_PERIOD_TICKS),
        .MIN_PULSE_TICKS  (MIN_PULSE_TICKS),
        .MAX_PULSE_TICKS  (MAX_PULSE_TICKS)
    ) u_pwm_az (
        .clk     (clk),
        .rst     (rst),
        .angle   (angle_az),
        .pwm_out (pwm_az)
    );

    servo_pwm #(
        .PWM_PERIOD_TICKS (PWM_PERIOD_TICKS),
        .MIN_PULSE_TICKS  (MIN_PULSE_TICKS),
        .MAX_PULSE_TICKS  (MAX_PULSE_TICKS)
    ) u_pwm_el (
        .clk     (clk),
        .rst     (rst),
        .angle   (angle_el),
        .pwm_out (pwm_el)
    );

    // 7-Segment Display Driver (Basys 3 onboard 4-digit display)
    seven_seg_driver u_7seg (
        .clk       (clk),
        .rst       (rst),
        .fsm_state (fsm_state),
        .inc_el    (inc_el),
        .dec_el    (dec_el),
        .inc_az    (inc_az),
        .dec_az    (dec_az),
        .seg       (seg),
        .an        (an)
    );

    // 16x2 Parallel LCD Driver (4-bit mode on Pmod JC, RW tied to GND)
    lcd16x2_driver u_lcd (
        .clk       (clk),
        .rst       (rst),
        .fsm_state (fsm_state),
        .angle_az  (angle_az),
        .angle_el  (angle_el),
        .lcd_rs    (lcd_rs),
        .lcd_e     (lcd_e),
        .lcd_d     (lcd_d)
    );

    // LEDs:
    // led[0] = TR (Sag Ust), led[1] = TL (Sol Ust), led[2] = BR (Sag Alt), led[3] = BL (Sol Alt)
    // led[5:4] = FSM state (00:IDLE, 01:AUTO_TRACK, 10:AUTO_LOCK, 11:MANUAL)
    assign led[0]   = light_tr;
    assign led[1]   = light_tl;
    assign led[2]   = light_br;
    assign led[3]   = light_bl;
    assign led[5:4] = fsm_state;
endmodule
