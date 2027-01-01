library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- 2-FF synchronizer + counter-based debouncer
entity sync_debounce is
    generic (
        DEBOUNCE_LIMIT : integer := 1000000  -- 10 ms at 100 MHz
    );
    port (
        clk  : in  std_logic;
        rst  : in  std_logic;
        din  : in  std_logic;
        dout : out std_logic
    );
end entity sync_debounce;

architecture rtl of sync_debounce is
    signal sync_0   : std_logic := '0';
    signal sync_1   : std_logic := '0';
    signal dout_reg : std_logic := '0';
    signal cnt      : unsigned(22 downto 0) := (others => '0');
begin
    dout <= dout_reg;

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                sync_0   <= '0';
                sync_1   <= '0';
                cnt      <= (others => '0');
                dout_reg <= '0';
            else
                sync_0 <= din;
                sync_1 <= sync_0;

                if sync_1 = dout_reg then
                    cnt <= (others => '0');
                else
                    if cnt >= to_unsigned(DEBOUNCE_LIMIT - 1, cnt'length) then
                        dout_reg <= sync_1;
                        cnt      <= (others => '0');
                    else
                        cnt <= cnt + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;
end architecture rtl;
