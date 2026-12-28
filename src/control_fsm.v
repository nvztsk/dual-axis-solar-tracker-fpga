`timescale 1ns / 1ps

// 4-state synchronous FSM
// 00: IDLE       -> Servos return to 90 deg home
// 01: AUTO_TRACK -> Step servos toward light
// 10: AUTO_LOCK  -> Balanced, hold PWM steady (no jitter)
// 11: MANUAL     -> Pushbuttons control servos
module control_fsm (
    input  wire       clk,
    input  wire       rst,
    input  wire       sw_en,    // SW1: 0 = IDLE, 1 = Active
    input  wire       sw_mode,  // SW0: 0 = Auto, 1 = Manual
    input  wire       all_eq,   // 1 when both axes are balanced
    output reg  [1:0] state,
    output wire       home_en,  // Load 90 deg in IDLE
    output wire       step_en   // Allow angle counters to step
);
    localparam [1:0] S_IDLE       = 2'b00;
    localparam [1:0] S_AUTO_TRACK = 2'b01;
    localparam [1:0] S_AUTO_LOCK  = 2'b10;
    localparam [1:0] S_MANUAL     = 2'b11;

    reg [1:0] next_state;

    // State register
    always @(posedge clk) begin
        if (rst)
            state <= S_IDLE;
        else
            state <= next_state;
    end

    // Next-state combinational logic
    always @(*) begin
        if (!sw_en) begin
            next_state = S_IDLE;
        end else if (sw_mode) begin
            next_state = S_MANUAL;
        end else begin
            // Automatic mode (sw_en == 1 && sw_mode == 0)
            if (all_eq)
                next_state = S_AUTO_LOCK;
            else
                next_state = S_AUTO_TRACK;
        end
    end

    assign home_en = (state == S_IDLE);
    assign step_en = (state == S_AUTO_TRACK) || (state == S_MANUAL);
endmodule
