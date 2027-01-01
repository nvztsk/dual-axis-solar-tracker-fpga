library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- 8-bit saturating Up/Down angle counter with home (90 deg) load
entity axis_counter is
    generic (
        MIN_ANGLE  : integer := 0;
        MAX_ANGLE  : integer := 180;
        HOME_ANGLE : integer := 90
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        home_en   : in  std_logic;                     -- Load HOME_ANGLE when in IDLE
        step_en   : in  std_logic;                     -- Active in AUTO_TRACK or MANUAL
        step_tick : in  std_logic;                     -- 50 Hz enable pulse
        inc       : in  std_logic;
        dec       : in  std_logic;
        angle     : out std_logic_vector(7 downto 0)
    );
end entity axis_counter;

architecture rtl of axis_counter is
    signal angle_reg : unsigned(7 downto 0) := to_unsigned(HOME_ANGLE, 8);
begin
    angle <= std_logic_vector(angle_reg);

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' or home_en = '1' then
                angle_reg <= to_unsigned(HOME_ANGLE, 8);
            elsif step_en = '1' and step_tick = '1' then
                if inc = '1' and dec = '0' then
                    if angle_reg < to_unsigned(MAX_ANGLE, 8) then
                        angle_reg <= angle_reg + 1;
                    end if;
                elsif dec = '1' and inc = '0' then
                    if angle_reg > to_unsigned(MIN_ANGLE, 8) then
                        angle_reg <= angle_reg - 1;
                    end if;
                end if;
            end if;
        end if;
    end process;
end architecture rtl;
