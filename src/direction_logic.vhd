library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- 4-Corner LDR Comparator + Manual/Auto Mode MUX
-- LDR placement:
--   TL (Sol Ust) | TR (Sag Ust)
--   -------------+-------------
--   BL (Sol Alt) | BR (Sag Alt)
entity direction_logic is
    port (
        sw_mode : in  std_logic;  -- 0 = Auto (LDR), 1 = Manual (Buttons)
        ldr_tr  : in  std_logic;  -- 1 = light, 0 = dark (after polarity adjustment)
        ldr_tl  : in  std_logic;
        ldr_br  : in  std_logic;
        ldr_bl  : in  std_logic;
        btn_u   : in  std_logic;
        btn_d   : in  std_logic;
        btn_l   : in  std_logic;
        btn_r   : in  std_logic;
        inc_el  : out std_logic;  -- Move Up
        dec_el  : out std_logic;  -- Move Down
        inc_az  : out std_logic;  -- Move Left
        dec_az  : out std_logic;  -- Move Right
        all_eq  : out std_logic   -- Both axes balanced
    );
end entity direction_logic;

architecture rtl of direction_logic is
    signal top_sum    : unsigned(1 downto 0);
    signal bot_sum    : unsigned(1 downto 0);
    signal left_sum   : unsigned(1 downto 0);
    signal right_sum  : unsigned(1 downto 0);

    signal auto_up    : std_logic;
    signal auto_down  : std_logic;
    signal auto_left  : std_logic;
    signal auto_right : std_logic;

    signal man_up     : std_logic;
    signal man_down   : std_logic;
    signal man_left   : std_logic;
    signal man_right  : std_logic;
begin
    -- Count lit sensors on each side (0, 1, or 2)
    top_sum   <= unsigned'('0' & ldr_tl) + unsigned'('0' & ldr_tr);
    bot_sum   <= unsigned'('0' & ldr_bl) + unsigned'('0' & ldr_br);
    left_sum  <= unsigned'('0' & ldr_tl) + unsigned'('0' & ldr_bl);
    right_sum <= unsigned'('0' & ldr_tr) + unsigned'('0' & ldr_br);

    -- Automatic direction signals
    auto_up    <= '1' when top_sum   > bot_sum   else '0';
    auto_down  <= '1' when bot_sum   > top_sum   else '0';
    auto_left  <= '1' when left_sum  > right_sum else '0';
    auto_right <= '1' when right_sum > left_sum  else '0';

    all_eq <= '1' when (top_sum = bot_sum and left_sum = right_sum) else '0';

    -- Manual direction signals (opposite buttons held together cancel out)
    man_up    <= btn_u and (not btn_d);
    man_down  <= (not btn_u) and btn_d;
    man_left  <= btn_l and (not btn_r);
    man_right <= (not btn_l) and btn_r;

    -- Mode MUX
    inc_el <= man_up    when sw_mode = '1' else auto_up;
    dec_el <= man_down  when sw_mode = '1' else auto_down;
    inc_az <= man_left  when sw_mode = '1' else auto_left;
    dec_az <= man_right when sw_mode = '1' else auto_right;
end architecture rtl;
