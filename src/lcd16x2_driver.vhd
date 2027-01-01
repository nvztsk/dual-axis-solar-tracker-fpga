library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- HD44780 16x2 Parallel LCD Driver (4-bit mode, Write-Only: RW tied to GND)
-- Displays:
--   Line 1: "MODE: IDLE      " / "MODE: AUTO TRACK" / "MODE: AUTO LOCK " / "MODE: MANUAL    "
--   Line 2: "AZ:090   EL:090 " (live azimuth & elevation angles)
entity lcd16x2_driver is
    generic (
        CLK_FREQ_HZ : integer := 100000000
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        fsm_state : in  std_logic_vector(1 downto 0);  -- 00:IDLE, 01:AUTO_TRACK, 10:AUTO_LOCK, 11:MANUAL
        angle_az  : in  std_logic_vector(7 downto 0);  -- 0..180
        angle_el  : in  std_logic_vector(7 downto 0);  -- 15..165
        lcd_rs    : out std_logic;                     -- LCD Pin 4 (RS)
        lcd_e     : out std_logic;                     -- LCD Pin 6 (E)
        lcd_d     : out std_logic_vector(3 downto 0)   -- LCD Pins 14..11 ({D7, D6, D5, D4})
    );
end entity lcd16x2_driver;

architecture rtl of lcd16x2_driver is
    -- Helper function to convert ASCII character literal to 8-bit std_logic_vector
    function ascii_byte(c : character) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(character'pos(c), 8));
    end function ascii_byte;

    -- Timing constants at 100 MHz (10 ns per tick)
    constant T_PWR_WAIT  : unsigned(23 downto 0) := to_unsigned(5000000, 24);   -- 50 ms
    constant T_SETUP     : unsigned(23 downto 0) := to_unsigned(200, 24);       -- 2 us
    constant T_EN_PULSE  : unsigned(23 downto 0) := to_unsigned(500, 24);       -- 5 us
    constant T_NIB_GAP   : unsigned(23 downto 0) := to_unsigned(5000, 24);      -- 50 us
    constant T_CMD_SHORT : unsigned(23 downto 0) := to_unsigned(10000, 24);     -- 100 us
    constant T_CMD_1MS   : unsigned(23 downto 0) := to_unsigned(100000, 24);    -- 1 ms
    constant T_CMD_5MS   : unsigned(23 downto 0) := to_unsigned(500000, 24);    -- 5 ms
    constant T_REFRESH   : unsigned(23 downto 0) := to_unsigned(10000000, 24);  -- 100 ms (10 Hz)

    -- Snapshot values at start of each screen refresh
    signal snap_state : std_logic_vector(1 downto 0) := "00";
    signal snap_az    : unsigned(7 downto 0) := to_unsigned(90, 8);
    signal snap_el    : unsigned(7 downto 0) := to_unsigned(90, 8);

    -- BCD digits (0..9)
    signal az_h, az_t, az_o : unsigned(3 downto 0);
    signal el_h, el_t, el_o : unsigned(3 downto 0);

    -- Step lookup signals
    signal step        : unsigned(5 downto 0) := (others => '0');
    signal next_rs     : std_logic;
    signal next_byte   : std_logic_vector(7 downto 0);
    signal next_single : std_logic;
    signal next_wait   : unsigned(23 downto 0);

    -- Transfer Sub-FSM
    type t_lcd_state is (
        ST_PWR_WAIT,
        ST_LOAD,
        ST_SETUP,
        ST_EN_HI,
        ST_EN_LO,
        ST_NIB_GAP,
        ST_POST_WAIT
    );

    signal st            : t_lcd_state := ST_PWR_WAIT;
    signal timer         : unsigned(23 downto 0) := (others => '0');
    signal cur_rs        : std_logic := '0';
    signal cur_byte      : std_logic_vector(7 downto 0) := (others => '0');
    signal cur_single    : std_logic := '0';
    signal cur_post_wait : unsigned(23 downto 0) := T_CMD_SHORT;
    signal nib_phase     : std_logic := '0';  -- '0' = high nibble, '1' = low nibble

    signal lcd_rs_reg : std_logic := '0';
    signal lcd_e_reg  : std_logic := '0';
    signal lcd_d_reg  : std_logic_vector(3 downto 0) := (others => '0');
begin
    lcd_rs <= lcd_rs_reg;
    lcd_e  <= lcd_e_reg;
    lcd_d  <= lcd_d_reg;

    -- Division-free angle (0..180) to 3-digit BCD conversion
    process(snap_az, snap_el)
        variable az_rem : unsigned(7 downto 0);
        variable el_rem : unsigned(7 downto 0);
    begin
        -- Azimuth BCD
        if snap_az >= 100 then
            az_h   <= to_unsigned(1, 4);
            az_rem := snap_az - 100;
        else
            az_h   <= to_unsigned(0, 4);
            az_rem := snap_az;
        end if;

        if    az_rem >= 90 then az_t <= to_unsigned(9, 4); az_o <= resize(az_rem - 90, 4);
        elsif az_rem >= 80 then az_t <= to_unsigned(8, 4); az_o <= resize(az_rem - 80, 4);
        elsif az_rem >= 70 then az_t <= to_unsigned(7, 4); az_o <= resize(az_rem - 70, 4);
        elsif az_rem >= 60 then az_t <= to_unsigned(6, 4); az_o <= resize(az_rem - 60, 4);
        elsif az_rem >= 50 then az_t <= to_unsigned(5, 4); az_o <= resize(az_rem - 50, 4);
        elsif az_rem >= 40 then az_t <= to_unsigned(4, 4); az_o <= resize(az_rem - 40, 4);
        elsif az_rem >= 30 then az_t <= to_unsigned(3, 4); az_o <= resize(az_rem - 30, 4);
        elsif az_rem >= 20 then az_t <= to_unsigned(2, 4); az_o <= resize(az_rem - 20, 4);
        elsif az_rem >= 10 then az_t <= to_unsigned(1, 4); az_o <= resize(az_rem - 10, 4);
        else                    az_t <= to_unsigned(0, 4); az_o <= az_rem(3 downto 0);
        end if;

        -- Elevation BCD
        if snap_el >= 100 then
            el_h   <= to_unsigned(1, 4);
            el_rem := snap_el - 100;
        else
            el_h   <= to_unsigned(0, 4);
            el_rem := snap_el;
        end if;

        if    el_rem >= 90 then el_t <= to_unsigned(9, 4); el_o <= resize(el_rem - 90, 4);
        elsif el_rem >= 80 then el_t <= to_unsigned(8, 4); el_o <= resize(el_rem - 80, 4);
        elsif el_rem >= 70 then el_t <= to_unsigned(7, 4); el_o <= resize(el_rem - 70, 4);
        elsif el_rem >= 60 then el_t <= to_unsigned(6, 4); el_o <= resize(el_rem - 60, 4);
        elsif el_rem >= 50 then el_t <= to_unsigned(5, 4); el_o <= resize(el_rem - 50, 4);
        elsif el_rem >= 40 then el_t <= to_unsigned(4, 4); el_o <= resize(el_rem - 40, 4);
        elsif el_rem >= 30 then el_t <= to_unsigned(3, 4); el_o <= resize(el_rem - 30, 4);
        elsif el_rem >= 20 then el_t <= to_unsigned(2, 4); el_o <= resize(el_rem - 20, 4);
        elsif el_rem >= 10 then el_t <= to_unsigned(1, 4); el_o <= resize(el_rem - 10, 4);
        else                    el_t <= to_unsigned(0, 4); el_o <= el_rem(3 downto 0);
        end if;
    end process;

    -- Command / character lookup table for initialization & refresh loop
    process(step, snap_state, az_h, az_t, az_o, el_h, el_t, el_o)
    begin
        next_rs     <= '0';
        next_byte   <= x"20";  -- space
        next_single <= '0';
        next_wait   <= T_CMD_SHORT;

        case to_integer(step) is
            -- Initialization sequence
            when 0 => next_rs <= '0'; next_byte <= x"30"; next_single <= '1'; next_wait <= T_CMD_5MS;
            when 1 => next_rs <= '0'; next_byte <= x"30"; next_single <= '1'; next_wait <= T_CMD_1MS;
            when 2 => next_rs <= '0'; next_byte <= x"30"; next_single <= '1'; next_wait <= T_CMD_1MS;
            when 3 => next_rs <= '0'; next_byte <= x"20"; next_single <= '1'; next_wait <= T_CMD_1MS;
            when 4 => next_rs <= '0'; next_byte <= x"28"; next_single <= '0'; next_wait <= T_CMD_1MS;  -- 4-bit, 2 lines
            when 5 => next_rs <= '0'; next_byte <= x"0C"; next_single <= '0'; next_wait <= T_CMD_1MS;  -- Display ON
            when 6 => next_rs <= '0'; next_byte <= x"06"; next_single <= '0'; next_wait <= T_CMD_1MS;  -- Entry mode
            when 7 => next_rs <= '0'; next_byte <= x"01"; next_single <= '0'; next_wait <= T_CMD_5MS;  -- Clear

            -- Line 1: DDRAM address 0x00
            when 8  => next_rs <= '0'; next_byte <= x"80";
            when 9  => next_rs <= '1'; next_byte <= ascii_byte('M');
            when 10 => next_rs <= '1'; next_byte <= ascii_byte('O');
            when 11 => next_rs <= '1'; next_byte <= ascii_byte('D');
            when 12 => next_rs <= '1'; next_byte <= ascii_byte('E');
            when 13 => next_rs <= '1'; next_byte <= ascii_byte(':');
            when 14 => next_rs <= '1'; next_byte <= ascii_byte(' ');

            when 15 =>
                next_rs <= '1';
                case snap_state is
                    when "00"   => next_byte <= ascii_byte('I');
                    when "01"   => next_byte <= ascii_byte('A');
                    when "10"   => next_byte <= ascii_byte('A');
                    when others => next_byte <= ascii_byte('M');
                end case;
            when 16 =>
                next_rs <= '1';
                case snap_state is
                    when "00"   => next_byte <= ascii_byte('D');
                    when "01"   => next_byte <= ascii_byte('U');
                    when "10"   => next_byte <= ascii_byte('U');
                    when others => next_byte <= ascii_byte('A');
                end case;
            when 17 =>
                next_rs <= '1';
                case snap_state is
                    when "00"   => next_byte <= ascii_byte('L');
                    when "01"   => next_byte <= ascii_byte('T');
                    when "10"   => next_byte <= ascii_byte('T');
                    when others => next_byte <= ascii_byte('N');
                end case;
            when 18 =>
                next_rs <= '1';
                case snap_state is
                    when "00"   => next_byte <= ascii_byte('E');
                    when "01"   => next_byte <= ascii_byte('O');
                    when "10"   => next_byte <= ascii_byte('O');
                    when others => next_byte <= ascii_byte('U');
                end case;
            when 19 =>
                next_rs <= '1';
                if snap_state = "11" then
                    next_byte <= ascii_byte('A');
                else
                    next_byte <= ascii_byte(' ');
                end if;
            when 20 =>
                next_rs <= '1';
                case snap_state is
                    when "01"   => next_byte <= ascii_byte('T');
                    when "10"   => next_byte <= ascii_byte('L');
                    when "11"   => next_byte <= ascii_byte('L');
                    when others => next_byte <= ascii_byte(' ');
                end case;
            when 21 =>
                next_rs <= '1';
                case snap_state is
                    when "01"   => next_byte <= ascii_byte('R');
                    when "10"   => next_byte <= ascii_byte('O');
                    when others => next_byte <= ascii_byte(' ');
                end case;
            when 22 =>
                next_rs <= '1';
                case snap_state is
                    when "01"   => next_byte <= ascii_byte('A');
                    when "10"   => next_byte <= ascii_byte('C');
                    when others => next_byte <= ascii_byte(' ');
                end case;
            when 23 =>
                next_rs <= '1';
                case snap_state is
                    when "01"   => next_byte <= ascii_byte('C');
                    when "10"   => next_byte <= ascii_byte('K');
                    when others => next_byte <= ascii_byte(' ');
                end case;
            when 24 =>
                next_rs <= '1';
                if snap_state = "01" then
                    next_byte <= ascii_byte('K');
                else
                    next_byte <= ascii_byte(' ');
                end if;

            -- Line 2: DDRAM address 0x40 ("AZ:xxx   EL:xxx ")
            when 25 => next_rs <= '0'; next_byte <= x"C0";
            when 26 => next_rs <= '1'; next_byte <= ascii_byte('A');
            when 27 => next_rs <= '1'; next_byte <= ascii_byte('Z');
            when 28 => next_rs <= '1'; next_byte <= ascii_byte(':');
            when 29 => next_rs <= '1'; next_byte <= std_logic_vector(x"30" + resize(az_h, 8));
            when 30 => next_rs <= '1'; next_byte <= std_logic_vector(x"30" + resize(az_t, 8));
            when 31 => next_rs <= '1'; next_byte <= std_logic_vector(x"30" + resize(az_o, 8));
            when 32 => next_rs <= '1'; next_byte <= ascii_byte(' ');
            when 33 => next_rs <= '1'; next_byte <= ascii_byte(' ');
            when 34 => next_rs <= '1'; next_byte <= ascii_byte(' ');
            when 35 => next_rs <= '1'; next_byte <= ascii_byte('E');
            when 36 => next_rs <= '1'; next_byte <= ascii_byte('L');
            when 37 => next_rs <= '1'; next_byte <= ascii_byte(':');
            when 38 => next_rs <= '1'; next_byte <= std_logic_vector(x"30" + resize(el_h, 8));
            when 39 => next_rs <= '1'; next_byte <= std_logic_vector(x"30" + resize(el_t, 8));
            when 40 => next_rs <= '1'; next_byte <= std_logic_vector(x"30" + resize(el_o, 8));
            when 41 => next_rs <= '1'; next_byte <= ascii_byte(' '); next_wait <= T_REFRESH;

            when others =>
                next_rs   <= '0';
                next_byte <= x"80";
        end case;
    end process;

    -- Synchronous 4-bit transfer sub-FSM
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                st            <= ST_PWR_WAIT;
                timer         <= (others => '0');
                step          <= (others => '0');
                lcd_rs_reg    <= '0';
                lcd_e_reg     <= '0';
                lcd_d_reg     <= (others => '0');
                cur_rs        <= '0';
                cur_byte      <= (others => '0');
                cur_single    <= '0';
                cur_post_wait <= T_CMD_SHORT;
                nib_phase     <= '0';
                snap_state    <= "00";
                snap_az       <= to_unsigned(90, 8);
                snap_el       <= to_unsigned(90, 8);
            else
                case st is
                    when ST_PWR_WAIT =>
                        lcd_rs_reg <= '0';
                        lcd_e_reg  <= '0';
                        lcd_d_reg  <= (others => '0');
                        if timer >= T_PWR_WAIT then
                            timer <= (others => '0');
                            step  <= (others => '0');
                            st    <= ST_LOAD;
                        else
                            timer <= timer + 1;
                        end if;

                    when ST_LOAD =>
                        if step = to_unsigned(8, 6) then
                            snap_state <= fsm_state;
                            snap_az    <= unsigned(angle_az);
                            snap_el    <= unsigned(angle_el);
                        end if;
                        cur_rs        <= next_rs;
                        cur_byte      <= next_byte;
                        cur_single    <= next_single;
                        cur_post_wait <= next_wait;
                        nib_phase     <= '0';
                        timer         <= (others => '0');
                        st            <= ST_SETUP;

                    when ST_SETUP =>
                        lcd_rs_reg <= cur_rs;
                        if nib_phase = '0' then
                            lcd_d_reg <= cur_byte(7 downto 4);
                        else
                            lcd_d_reg <= cur_byte(3 downto 0);
                        end if;
                        lcd_e_reg <= '0';
                        if timer >= T_SETUP then
                            timer <= (others => '0');
                            st    <= ST_EN_HI;
                        else
                            timer <= timer + 1;
                        end if;

                    when ST_EN_HI =>
                        lcd_e_reg <= '1';
                        if timer >= T_EN_PULSE then
                            timer <= (others => '0');
                            st    <= ST_EN_LO;
                        else
                            timer <= timer + 1;
                        end if;

                    when ST_EN_LO =>
                        lcd_e_reg <= '0';
                        if timer >= T_EN_PULSE then
                            timer <= (others => '0');
                            if cur_single = '0' and nib_phase = '0' then
                                nib_phase <= '1';
                                st        <= ST_NIB_GAP;
                            else
                                st <= ST_POST_WAIT;
                            end if;
                        else
                            timer <= timer + 1;
                        end if;

                    when ST_NIB_GAP =>
                        if timer >= T_NIB_GAP then
                            timer <= (others => '0');
                            st    <= ST_SETUP;
                        else
                            timer <= timer + 1;
                        end if;

                    when ST_POST_WAIT =>
                        if timer >= cur_post_wait then
                            timer <= (others => '0');
                            if step = to_unsigned(41, 6) then
                                step <= to_unsigned(8, 6);
                            else
                                step <= step + 1;
                            end if;
                            st <= ST_LOAD;
                        else
                            timer <= timer + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;
