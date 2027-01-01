library ieee;
use ieee.std_logic_1164.all;

-- Top-Level Entity: Dual-Axis Solar Tracking System (Digilent Basys 3 FPGA)
entity solar_tracker_top is
    generic (
        -- User Configuration Generics
        LDR_ACTIVE_LOW     : std_logic := '0';      -- '1' if LDR outputs 0 on light, '0' if 1 on light
        INVERT_AZ          : std_logic := '0';      -- '1' to invert horizontal (Azimuth) direction
        INVERT_EL          : std_logic := '0';      -- '1' to invert vertical (Elevation) direction

        -- SG90 Servo PWM range at 100 MHz (0.60 ms - 2.40 ms -> exact 1000 ticks/deg)
        MIN_PULSE_TICKS    : integer   := 60000;
        MAX_PULSE_TICKS    : integer   := 240000;

        -- Filter & Timing Generics (overridable from testbenches for fast simulation)
        DEBOUNCE_LIMIT     : integer   := 1000000;  -- 10 ms (buttons & switches)
        LDR_DEBOUNCE_LIMIT : integer   := 5000000;  -- 50 ms (LDR 50 Hz flicker filter)
        STEP_DIVIDER       : integer   := 2000000;  -- 50 Hz (1 deg per 20 ms PWM frame)
        PWM_PERIOD_TICKS   : integer   := 2000000   -- 50 Hz (20 ms) @ 100 MHz
    );
    port (
        clk    : in  std_logic;                      -- 100 MHz Basys 3 oscillator (W5)
        btn_c  : in  std_logic;                      -- BTNC: Reset -> 90 deg home
        btn_u  : in  std_logic;                      -- BTNU: Manual Up
        btn_d  : in  std_logic;                      -- BTND: Manual Down
        btn_l  : in  std_logic;                      -- BTNL: Manual Left
        btn_r  : in  std_logic;                      -- BTNR: Manual Right
        sw     : in  std_logic_vector(1 downto 0);   -- sw(1)=Enable, sw(0)=Mode (0:Auto, 1:Manual)
        ldr_tr : in  std_logic;                      -- JA1: Top-Right LDR
        ldr_tl : in  std_logic;                      -- JA2: Top-Left LDR
        ldr_br : in  std_logic;                      -- JA3: Bottom-Right LDR
        ldr_bl : in  std_logic;                      -- JA4: Bottom-Left LDR
        pwm_az : out std_logic;                      -- JB1: Azimuth Servo PWM (0-180 deg)
        pwm_el : out std_logic;                      -- JB2: Elevation Servo PWM (15-165 deg)
        led    : out std_logic_vector(5 downto 0);   -- led(3:0)=LDRs, led(5:4)=FSM state
        seg    : out std_logic_vector(6 downto 0);   -- 7-segment cathodes {g..a} (active-low)
        an     : out std_logic_vector(3 downto 0);   -- 7-segment anodes {an3..an0} (active-low)
        lcd_rs : out std_logic;                      -- JC1: LCD Pin 4 (RS)
        lcd_e  : out std_logic;                      -- JC2: LCD Pin 6 (E)
        lcd_d  : out std_logic_vector(3 downto 0)    -- JC3,JC4,JC7,JC8: LCD Pins 11..14 ({D7..D4})
    );
end entity solar_tracker_top;

architecture rtl of solar_tracker_top is
    -- Synchronized active-high reset
    signal rst_s0, rst_s1 : std_logic := '0';
    signal rst            : std_logic;

    -- Debounced buttons & switches
    signal db_btn_u, db_btn_d, db_btn_l, db_btn_r : std_logic;
    signal db_sw_mode, db_sw_en                   : std_logic;

    -- Debounced LDRs + polarity-normalized light flags
    signal db_ldr_tr, db_ldr_tl, db_ldr_br, db_ldr_bl : std_logic;
    signal light_tr, light_tl, light_br, light_bl     : std_logic;

    -- Internal control & data signals
    signal step_tick                                  : std_logic;
    signal inc_el, dec_el, inc_az, dec_az, all_eq     : std_logic;
    signal fsm_state                                  : std_logic_vector(1 downto 0);
    signal home_en, step_en                           : std_logic;
    signal az_inc_cmd, az_dec_cmd                     : std_logic;
    signal el_inc_cmd, el_dec_cmd                     : std_logic;
    signal angle_az, angle_el                         : std_logic_vector(7 downto 0);
begin
    -- 2-FF reset synchronizer
    process(clk)
    begin
        if rising_edge(clk) then
            rst_s0 <= btn_c;
            rst_s1 <= rst_s0;
        end if;
    end process;
    rst <= rst_s1;

    -- Debounced buttons & switches (10 ms)
    u_db_u   : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => btn_u, dout => db_btn_u);
    u_db_d   : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => btn_d, dout => db_btn_d);
    u_db_l   : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => btn_l, dout => db_btn_l);
    u_db_r   : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => btn_r, dout => db_btn_r);
    u_db_sw0 : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => sw(0), dout => db_sw_mode);
    u_db_sw1 : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => sw(1), dout => db_sw_en);

    -- Debounced LDRs (50 ms flicker filter)
    u_db_tr : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => LDR_DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => ldr_tr, dout => db_ldr_tr);
    u_db_tl : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => LDR_DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => ldr_tl, dout => db_ldr_tl);
    u_db_br : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => LDR_DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => ldr_br, dout => db_ldr_br);
    u_db_bl : entity work.sync_debounce generic map (DEBOUNCE_LIMIT => LDR_DEBOUNCE_LIMIT) port map (clk => clk, rst => rst, din => ldr_bl, dout => db_ldr_bl);

    -- Polarity normalization ('1' = illuminated, '0' = dark)
    light_tr <= (not db_ldr_tr) when LDR_ACTIVE_LOW = '1' else db_ldr_tr;
    light_tl <= (not db_ldr_tl) when LDR_ACTIVE_LOW = '1' else db_ldr_tl;
    light_br <= (not db_ldr_br) when LDR_ACTIVE_LOW = '1' else db_ldr_br;
    light_bl <= (not db_ldr_bl) when LDR_ACTIVE_LOW = '1' else db_ldr_bl;

    -- 50 Hz synchronous step enable tick
    u_step_gen : entity work.clock_enable_gen
        generic map (DIVIDER => STEP_DIVIDER)
        port map (
            clk  => clk,
            rst  => rst,
            tick => step_tick
        );

    -- 4-corner LDR comparator & Auto/Manual mode MUX
    u_dir : entity work.direction_logic
        port map (
            sw_mode => db_sw_mode,
            ldr_tr  => light_tr,
            ldr_tl  => light_tl,
            ldr_br  => light_br,
            ldr_bl  => light_bl,
            btn_u   => db_btn_u,
            btn_d   => db_btn_d,
            btn_l   => db_btn_l,
            btn_r   => db_btn_r,
            inc_el  => inc_el,
            dec_el  => dec_el,
            inc_az  => inc_az,
            dec_az  => dec_az,
            all_eq  => all_eq
        );

    -- 4-state synchronous control FSM
    u_fsm : entity work.control_fsm
        port map (
            clk     => clk,
            rst     => rst,
            sw_en   => db_sw_en,
            sw_mode => db_sw_mode,
            all_eq  => all_eq,
            state   => fsm_state,
            home_en => home_en,
            step_en => step_en
        );

    -- Optional mechanical axis inversion
    az_inc_cmd <= dec_az when INVERT_AZ = '1' else inc_az;
    az_dec_cmd <= inc_az when INVERT_AZ = '1' else dec_az;
    el_inc_cmd <= dec_el when INVERT_EL = '1' else inc_el;
    el_dec_cmd <= inc_el when INVERT_EL = '1' else dec_el;

    -- Saturating Angle Counters: Azimuth (0-180 deg), Elevation (15-165 deg)
    u_cnt_az : entity work.axis_counter
        generic map (
            MIN_ANGLE  => 0,
            MAX_ANGLE  => 180,
            HOME_ANGLE => 90
        )
        port map (
            clk       => clk,
            rst       => rst,
            home_en   => home_en,
            step_en   => step_en,
            step_tick => step_tick,
            inc       => az_inc_cmd,
            dec       => az_dec_cmd,
            angle     => angle_az
        );

    u_cnt_el : entity work.axis_counter
        generic map (
            MIN_ANGLE  => 15,
            MAX_ANGLE  => 165,
            HOME_ANGLE => 90
        )
        port map (
            clk       => clk,
            rst       => rst,
            home_en   => home_en,
            step_en   => step_en,
            step_tick => step_tick,
            inc       => el_inc_cmd,
            dec       => el_dec_cmd,
            angle     => angle_el
        );

    -- 50 Hz Servo PWM Generators
    u_pwm_az : entity work.servo_pwm
        generic map (
            PWM_PERIOD_TICKS => PWM_PERIOD_TICKS,
            MIN_PULSE_TICKS  => MIN_PULSE_TICKS,
            MAX_PULSE_TICKS  => MAX_PULSE_TICKS
        )
        port map (
            clk     => clk,
            rst     => rst,
            angle   => angle_az,
            pwm_out => pwm_az
        );

    u_pwm_el : entity work.servo_pwm
        generic map (
            PWM_PERIOD_TICKS => PWM_PERIOD_TICKS,
            MIN_PULSE_TICKS  => MIN_PULSE_TICKS,
            MAX_PULSE_TICKS  => MAX_PULSE_TICKS
        )
        port map (
            clk     => clk,
            rst     => rst,
            angle   => angle_el,
            pwm_out => pwm_el
        );

    -- Onboard 4-Digit 7-Segment Display Driver
    u_7seg : entity work.seven_seg_driver
        port map (
            clk       => clk,
            rst       => rst,
            fsm_state => fsm_state,
            inc_el    => inc_el,
            dec_el    => dec_el,
            inc_az    => inc_az,
            dec_az    => dec_az,
            seg       => seg,
            an        => an
        );

    -- 16x2 Parallel LCD Driver (4-bit write-only on Pmod JC)
    u_lcd : entity work.lcd16x2_driver
        port map (
            clk       => clk,
            rst       => rst,
            fsm_state => fsm_state,
            angle_az  => angle_az,
            angle_el  => angle_el,
            lcd_rs    => lcd_rs,
            lcd_e     => lcd_e,
            lcd_d     => lcd_d
        );

    -- Status LEDs: led(3:0) = TR,TL,BR,BL; led(5:4) = FSM state
    led(0)          <= light_tr;
    led(1)          <= light_tl;
    led(2)          <= light_br;
    led(3)          <= light_bl;
    led(5 downto 4) <= fsm_state;
end architecture rtl;
