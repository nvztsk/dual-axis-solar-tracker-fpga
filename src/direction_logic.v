`timescale 1ns / 1ps

// 4-Corner LDR Comparator + Manual/Auto Mode MUX
// LDR placement:
//   TL (Sol Ust) | TR (Sag Ust)
//   -------------+-------------
//   BL (Sol Alt) | BR (Sag Alt)
module direction_logic (
    input  wire sw_mode,  // 0 = Auto (LDR), 1 = Manual (Buttons)
    input  wire ldr_tr,   // 1 = light, 0 = dark (after polarity adjustment)
    input  wire ldr_tl,
    input  wire ldr_br,
    input  wire ldr_bl,
    input  wire btn_u,
    input  wire btn_d,
    input  wire btn_l,
    input  wire btn_r,
    output wire inc_el,   // Move Up
    output wire dec_el,   // Move Down
    output wire inc_az,   // Move Left (or CCW)
    output wire dec_az,   // Move Right (or CW)
    output wire all_eq    // Both axes balanced
);
    // Count lit sensors on each side (0, 1, or 2)
    wire [1:0] top_sum   = {1'b0, ldr_tl} + {1'b0, ldr_tr};
    wire [1:0] bot_sum   = {1'b0, ldr_bl} + {1'b0, ldr_br};
    wire [1:0] left_sum  = {1'b0, ldr_tl} + {1'b0, ldr_bl};
    wire [1:0] right_sum = {1'b0, ldr_tr} + {1'b0, ldr_br};

    // Automatic direction signals
    wire auto_up    = (top_sum   > bot_sum);
    wire auto_down  = (bot_sum   > top_sum);
    wire auto_left  = (left_sum  > right_sum);
    wire auto_right = (right_sum > left_sum);

    assign all_eq = (top_sum == bot_sum) && (left_sum == right_sum);

    // Manual direction signals (pressing opposite buttons together holds axis still)
    wire man_up    = btn_u & ~btn_d;
    wire man_down  = ~btn_u & btn_d;
    wire man_left  = btn_l & ~btn_r;
    wire man_right = ~btn_l & btn_r;

    // Mode MUX
    assign inc_el = sw_mode ? man_up    : auto_up;
    assign dec_el = sw_mode ? man_down  : auto_down;
    assign inc_az = sw_mode ? man_left  : auto_left;
    assign dec_az = sw_mode ? man_right : auto_right;
endmodule
