library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- 4-Digit 7-Segment Display Driver for Basys 3 (Active-Low segments & anodes)
-- Displays mode + movement direction:
--   IDLE       : IdLE
--   AUTO_LOCK  : Auto
--   AUTO_TRACK : A-U / A-d / A-L / A-r (or diagonal A-UL, A-Ur, A-dL, A-dr)
--   MANUAL     : nAn (idle) or n-U / n-d / n-L / n-r / diagonal
entity seven_seg_driver is
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        fsm_state : in  std_logic_vector(1 downto 0);  -- 00:IDLE, 01:AUTO_TRACK, 10:AUTO_LOCK, 11:MANUAL
        inc_el    : in  std_logic;                     -- Moving Up
        dec_el    : in  std_logic;                     -- Moving Down
        inc_az    : in  std_logic;                     -- Moving Left
        dec_az    : in  std_logic;                     -- Moving Right
        seg       : out std_logic_vector(6 downto 0);  -- {g, f, e, d, c, b, a} active-low
        an        : out std_logic_vector(3 downto 0)   -- {an3(left) .. an0(right)} active-low
    );
end entity seven_seg_driver;

architecture rtl of seven_seg_driver is
    constant S_IDLE       : std_logic_vector(1 downto 0) := "00";
    constant S_AUTO_TRACK : std_logic_vector(1 downto 0) := "01";
    constant S_AUTO_LOCK  : std_logic_vector(1 downto 0) := "10";
    constant S_MANUAL     : std_logic_vector(1 downto 0) := "11";

    -- Active-low 7-segment patterns: {g, f, e, d, c, b, a}
    constant CH_BLANK : std_logic_vector(6 downto 0) := "1111111";
    constant CH_DASH  : std_logic_vector(6 downto 0) := "0111111";
    constant CH_I     : std_logic_vector(6 downto 0) := "1001111";
    constant CH_d     : std_logic_vector(6 downto 0) := "0100001";
    constant CH_L     : std_logic_vector(6 downto 0) := "1000111";
    constant CH_E     : std_logic_vector(6 downto 0) := "0000110";
    constant CH_A     : std_logic_vector(6 downto 0) := "0001000";
    constant CH_LOWER_U : std_logic_vector(6 downto 0) := "1100011";
    constant CH_t       : std_logic_vector(6 downto 0) := "0000111";
    constant CH_o       : std_logic_vector(6 downto 0) := "0100011";
    constant CH_n       : std_logic_vector(6 downto 0) := "0101011";
    constant CH_UPPER_U : std_logic_vector(6 downto 0) := "1000001";
    constant CH_r       : std_logic_vector(6 downto 0) := "0101111";

    signal el_char   : std_logic_vector(6 downto 0);
    signal az_char   : std_logic_vector(6 downto 0);
    signal moving_el : std_logic;
    signal moving_az : std_logic;
    signal moving    : std_logic;

    signal d3, d2, d1, d0 : std_logic_vector(6 downto 0);
    signal refresh_cnt    : unsigned(18 downto 0) := (others => '0');
    signal digit_sel      : std_logic_vector(1 downto 0);
begin
    el_char   <= CH_UPPER_U when inc_el = '1' else CH_d when dec_el = '1' else CH_BLANK;
    az_char   <= CH_L       when inc_az = '1' else CH_r when dec_az = '1' else CH_BLANK;
    moving_el <= inc_el or dec_el;
    moving_az <= inc_az or dec_az;
    moving    <= moving_el or moving_az;

    -- Digit content mux
    process(fsm_state, moving, moving_el, moving_az, el_char, az_char)
    begin
        d3 <= CH_BLANK;
        d2 <= CH_BLANK;
        d1 <= CH_BLANK;
        d0 <= CH_BLANK;

        case fsm_state is
            when S_IDLE =>
                d3 <= CH_I;
                d2 <= CH_d;
                d1 <= CH_L;
                d0 <= CH_E;

            when S_AUTO_LOCK =>
                d3 <= CH_A;
                d2 <= CH_LOWER_U;
                d1 <= CH_t;
                d0 <= CH_o;

            when S_AUTO_TRACK =>
                d3 <= CH_A;
                d2 <= CH_DASH;
                if moving_el = '1' and moving_az = '1' then
                    d1 <= el_char;
                    d0 <= az_char;
                elsif moving_el = '1' then
                    d1 <= el_char;
                    d0 <= CH_BLANK;
                elsif moving_az = '1' then
                    d1 <= az_char;
                    d0 <= CH_BLANK;
                else
                    d1 <= CH_DASH;
                    d0 <= CH_BLANK;
                end if;

            when S_MANUAL =>
                if moving = '0' then
                    d3 <= CH_n;
                    d2 <= CH_A;
                    d1 <= CH_n;
                    d0 <= CH_BLANK;
                else
                    d3 <= CH_n;
                    d2 <= CH_DASH;
                    if moving_el = '1' and moving_az = '1' then
                        d1 <= el_char;
                        d0 <= az_char;
                    elsif moving_el = '1' then
                        d1 <= el_char;
                        d0 <= CH_BLANK;
                    else
                        d1 <= az_char;
                        d0 <= CH_BLANK;
                    end if;
                end if;

            when others =>
                null;
        end case;
    end process;

    -- Refresh counter (~190 Hz full 4-digit scan at 100 MHz)
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                refresh_cnt <= (others => '0');
            else
                refresh_cnt <= refresh_cnt + 1;
            end if;
        end if;
    end process;

    digit_sel <= std_logic_vector(refresh_cnt(18 downto 17));

    -- Time-multiplexing anode & cathode selector
    process(digit_sel, d0, d1, d2, d3)
    begin
        case digit_sel is
            when "00"   => an <= "1110"; seg <= d0;
            when "01"   => an <= "1101"; seg <= d1;
            when "10"   => an <= "1011"; seg <= d2;
            when others => an <= "0111"; seg <= d3;
        end case;
    end process;
end architecture rtl;
