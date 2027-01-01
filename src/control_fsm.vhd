library ieee;
use ieee.std_logic_1164.all;

-- 4-state synchronous Moore FSM
-- 00: IDLE       -> Servos return to 90 deg home
-- 01: AUTO_TRACK -> Step servos toward light
-- 10: AUTO_LOCK  -> Balanced, hold PWM steady (no jitter)
-- 11: MANUAL     -> Pushbuttons control servos
entity control_fsm is
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        sw_en   : in  std_logic;                     -- SW1: 0 = IDLE, 1 = Active
        sw_mode : in  std_logic;                     -- SW0: 0 = Auto, 1 = Manual
        all_eq  : in  std_logic;                     -- 1 when both axes are balanced
        state   : out std_logic_vector(1 downto 0);
        home_en : out std_logic;                     -- Load 90 deg in IDLE
        step_en : out std_logic                      -- Allow angle counters to step
    );
end entity control_fsm;

architecture rtl of control_fsm is
    constant S_IDLE       : std_logic_vector(1 downto 0) := "00";
    constant S_AUTO_TRACK : std_logic_vector(1 downto 0) := "01";
    constant S_AUTO_LOCK  : std_logic_vector(1 downto 0) := "10";
    constant S_MANUAL     : std_logic_vector(1 downto 0) := "11";

    signal state_reg  : std_logic_vector(1 downto 0) := S_IDLE;
    signal next_state : std_logic_vector(1 downto 0);
begin
    -- State register
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state_reg <= S_IDLE;
            else
                state_reg <= next_state;
            end if;
        end if;
    end process;

    -- Next-state combinational logic
    process(sw_en, sw_mode, all_eq)
    begin
        if sw_en = '0' then
            next_state <= S_IDLE;
        elsif sw_mode = '1' then
            next_state <= S_MANUAL;
        else
            if all_eq = '1' then
                next_state <= S_AUTO_LOCK;
            else
                next_state <= S_AUTO_TRACK;
            end if;
        end if;
    end process;

    state   <= state_reg;
    home_en <= '1' when state_reg = S_IDLE else '0';
    step_en <= '1' when (state_reg = S_AUTO_TRACK or state_reg = S_MANUAL) else '0';
end architecture rtl;
