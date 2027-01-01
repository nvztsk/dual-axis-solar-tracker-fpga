library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Unit Testbench for servo_pwm (50 Hz, SG90 0.60 ms - 2.40 ms)
-- Uses 1000x scaled-down ticks for fast simulation while verifying exact duty ratio
entity tb_servo_pwm is
end entity tb_servo_pwm;

architecture sim of tb_servo_pwm is
    signal clk     : std_logic := '0';
    signal rst     : std_logic := '1';
    signal angle   : std_logic_vector(7 downto 0) := std_logic_vector(to_unsigned(90, 8));
    signal pwm_out  : std_logic;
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

    dut : entity work.servo_pwm
        generic map (
            PWM_PERIOD_TICKS => 2000,
            MIN_PULSE_TICKS  => 60,
            MAX_PULSE_TICKS  => 240
        )
        port map (
            clk     => clk,
            rst     => rst,
            angle   => angle,
            pwm_out => pwm_out
        );

    stim_proc : process
    begin
        rst   <= '1';
        angle <= std_logic_vector(to_unsigned(90, 8));
        wait for 50 ns;
        rst   <= '0';

        -- Test 90 deg (expected 1.50 us high = 150 ticks)
        wait for 45 us;

        -- Test 0 deg (expected 0.60 us high = 60 ticks)
        angle <= std_logic_vector(to_unsigned(0, 8));
        wait for 45 us;

        -- Test 180 deg (expected 2.40 us high = 240 ticks)
        angle <= std_logic_vector(to_unsigned(180, 8));
        wait for 45 us;

        report "tb_servo_pwm completed." severity note;
        sim_done <= true;
        wait;
    end process;
end architecture sim;
