library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Full System Testbench: IDLE, AUTO_TRACK, AUTO_LOCK, MANUAL, and Reset
entity tb_solar_tracker_top is
end entity tb_solar_tracker_top;

architecture sim of tb_solar_tracker_top is
    signal clk    : std_logic := '0';
    signal btn_c  : std_logic := '1';
    signal btn_u, btn_d, btn_l, btn_r : std_logic := '0';
    signal sw     : std_logic_vector(1 downto 0) := "00";
    signal ldr_tr, ldr_tl, ldr_br, ldr_bl : std_logic := '0';
    signal pwm_az, pwm_el : std_logic;
    signal led    : std_logic_vector(5 downto 0);
    signal seg    : std_logic_vector(6 downto 0);
    signal an     : std_logic_vector(3 downto 0);
    signal lcd_rs, lcd_e : std_logic;
    signal lcd_d    : std_logic_vector(3 downto 0);
    signal sim_done : boolean := false;
begin
    -- 100 MHz clock (10 ns period)
    clk_proc : process
    begin
        while not sim_done loop
            clk <= '0'; wait for 5 ns;
            clk <= '1'; wait for 5 ns;
        end loop;
        wait;
    end process;

    dut : entity work.solar_tracker_top
        generic map (
            LDR_ACTIVE_LOW     => '0',
            INVERT_AZ          => '0',
            INVERT_EL          => '0',
            MIN_PULSE_TICKS    => 60,
            MAX_PULSE_TICKS    => 240,
            DEBOUNCE_LIMIT     => 4,
            LDR_DEBOUNCE_LIMIT => 4,
            STEP_DIVIDER       => 20,
            PWM_PERIOD_TICKS   => 2000
        )
        port map (
            clk    => clk,
            btn_c  => btn_c,
            btn_u  => btn_u,
            btn_d  => btn_d,
            btn_l  => btn_l,
            btn_r  => btn_r,
            sw     => sw,
            ldr_tr => ldr_tr,
            ldr_tl => ldr_tl,
            ldr_br => ldr_br,
            ldr_bl => ldr_bl,
            pwm_az => pwm_az,
            pwm_el => pwm_el,
            led    => led,
            seg    => seg,
            an     => an,
            lcd_rs => lcd_rs,
            lcd_e  => lcd_e,
            lcd_d  => lcd_d
        );

    stim_proc : process
    begin
        -- Reset -> IDLE
        btn_c  <= '1';
        btn_u  <= '0'; btn_d <= '0'; btn_l <= '0'; btn_r <= '0';
        sw     <= "00";
        ldr_tr <= '0'; ldr_tl <= '0'; ldr_br <= '0'; ldr_bl <= '0';
        wait for 100 ns;
        btn_c  <= '0';
        wait for 200 ns;

        -- 1) AUTO_TRACK: Light on Top-Left (TL=1) -> El Up, Az Left
        sw     <= "10";
        ldr_tl <= '1';
        wait for 20 us;

        -- 2) AUTO_LOCK: All 4 LDRs balanced -> FSM goes to 10
        ldr_tr <= '1'; ldr_br <= '1'; ldr_bl <= '1';
        wait for 5 us;

        -- 3) MANUAL: SW1=1, SW0=1 -> Press Down and Right
        sw    <= "11";
        btn_d <= '1';
        btn_r <= '1';
        wait for 5 us;

        -- Opposite buttons pressed together -> hold axis still
        btn_u <= '1';
        btn_l <= '1';
        wait for 2 us;
        btn_u <= '0'; btn_d <= '0'; btn_l <= '0'; btn_r <= '0';

        -- 4) Return to IDLE (SW1=0) -> both axes return to 90 deg
        sw <= "00";
        wait for 25 us;

        report "tb_solar_tracker_top completed." severity note;
        sim_done <= true;
        wait;
    end process;
end architecture sim;
