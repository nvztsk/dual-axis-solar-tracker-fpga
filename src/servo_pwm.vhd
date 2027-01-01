library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- 50 Hz (20 ms) Glitch-Free Servo PWM Generator
-- Default configured for SG90: 0.60 ms (0 deg) .. 1.50 ms (90 deg) .. 2.40 ms (180 deg)
entity servo_pwm is
    generic (
        PWM_PERIOD_TICKS : integer := 2000000;  -- 20 ms at 100 MHz
        MIN_PULSE_TICKS  : integer := 60000;    -- 0.60 ms (0 deg)
        MAX_PULSE_TICKS  : integer := 240000    -- 2.40 ms (180 deg)
    );
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        angle   : in  std_logic_vector(7 downto 0);  -- 0..180
        pwm_out : out std_logic
    );
end entity servo_pwm;

architecture rtl of servo_pwm is
    constant TICKS_PER_DEG : integer := (MAX_PULSE_TICKS - MIN_PULSE_TICKS) / 180;

    signal period_cnt  : unsigned(20 downto 0) := (others => '0');
    signal pulse_width : unsigned(20 downto 0) := to_unsigned(MIN_PULSE_TICKS + (90 * TICKS_PER_DEG), 21);
    signal pwm_reg     : std_logic := '0';
begin
    pwm_out <= pwm_reg;

    -- Latch pulse_width safely at the start of each 20 ms period to prevent mid-cycle glitches
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                period_cnt  <= (others => '0');
                pulse_width <= to_unsigned(MIN_PULSE_TICKS + (90 * TICKS_PER_DEG), 21);
                pwm_reg     <= '0';
            else
                if period_cnt >= to_unsigned(PWM_PERIOD_TICKS - 1, 21) then
                    period_cnt  <= (others => '0');
                    pulse_width <= to_unsigned(MIN_PULSE_TICKS + (to_integer(unsigned(angle)) * TICKS_PER_DEG), 21);
                else
                    period_cnt <= period_cnt + 1;
                end if;

                if period_cnt < pulse_width then
                    pwm_reg <= '1';
                else
                    pwm_reg <= '0';
                end if;
            end if;
        end if;
    end process;
end architecture rtl;
