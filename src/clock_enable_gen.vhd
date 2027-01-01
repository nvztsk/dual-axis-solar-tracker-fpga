library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Generates a 1-clock-cycle synchronous enable pulse from 100 MHz clock
entity clock_enable_gen is
    generic (
        DIVIDER : integer := 2000000  -- 100 MHz / 2,000,000 = 50 Hz
    );
    port (
        clk  : in  std_logic;
        rst  : in  std_logic;
        tick : out std_logic
    );
end entity clock_enable_gen;

architecture rtl of clock_enable_gen is
    signal cnt      : unsigned(23 downto 0) := (others => '0');
    signal tick_reg : std_logic := '0';
begin
    tick <= tick_reg;

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                cnt      <= (others => '0');
                tick_reg <= '0';
            elsif cnt >= to_unsigned(DIVIDER - 1, cnt'length) then
                cnt      <= (others => '0');
                tick_reg <= '1';
            else
                cnt      <= cnt + 1;
                tick_reg <= '0';
            end if;
        end if;
    end process;
end architecture rtl;
