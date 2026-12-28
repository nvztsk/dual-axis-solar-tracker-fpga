`timescale 1ns / 1ps

// 4-Digit 7-Segment Display Driver for Basys 3 (Active-Low segments & anodes)
// Displays mode + movement direction:
//   IDLE       : IdLE
//   AUTO_LOCK  : Auto
//   AUTO_TRACK : A-U / A-d / A-L / A-r (or diagonal A-UL, A-Ur, A-dL, A-dr)
//   MANUAL     : nAn (idle) or n-U / n-d / n-L / n-r / diagonal
module seven_seg_driver (
    input  wire       clk,
    input  wire       rst,
    input  wire [1:0] fsm_state,  // 00:IDLE, 01:AUTO_TRACK, 10:AUTO_LOCK, 11:MANUAL
    input  wire       inc_el,     // Moving Up
    input  wire       dec_el,     // Moving Down
    input  wire       inc_az,     // Moving Left
    input  wire       dec_az,     // Moving Right
    output reg  [6:0] seg,        // {g, f, e, d, c, b, a} active-low
    output reg  [3:0] an          // {an3(left) .. an0(right)} active-low
);
    localparam [1:0] S_IDLE       = 2'b00;
    localparam [1:0] S_AUTO_TRACK = 2'b01;
    localparam [1:0] S_AUTO_LOCK  = 2'b10;
    localparam [1:0] S_MANUAL     = 2'b11;

    // Active-low 7-segment patterns: {g, f, e, d, c, b, a}
    localparam [6:0] CH_BLANK = 7'b111_1111;
    localparam [6:0] CH_DASH  = 7'b011_1111;
    localparam [6:0] CH_I     = 7'b100_1111;
    localparam [6:0] CH_d     = 7'b010_0001;
    localparam [6:0] CH_L     = 7'b100_0111;
    localparam [6:0] CH_E     = 7'b000_0110;
    localparam [6:0] CH_A     = 7'b000_1000;
    localparam [6:0] CH_u     = 7'b110_0011;
    localparam [6:0] CH_t     = 7'b000_0111;
    localparam [6:0] CH_o     = 7'b010_0011;
    localparam [6:0] CH_n     = 7'b010_1011;
    localparam [6:0] CH_U     = 7'b100_0001;
    localparam [6:0] CH_r     = 7'b010_1111;

    // Direction characters
    wire [6:0] el_char = inc_el ? CH_U : (dec_el ? CH_d : CH_BLANK);
    wire [6:0] az_char = inc_az ? CH_L : (dec_az ? CH_r : CH_BLANK);
    wire       moving_el = inc_el | dec_el;
    wire       moving_az = inc_az | dec_az;
    wire       moving    = moving_el | moving_az;

    // 4 digit patterns (d3 = leftmost, d0 = rightmost)
    reg [6:0] d3, d2, d1, d0;

    always @(*) begin
        case (fsm_state)
            S_IDLE: begin
                d3 = CH_I;
                d2 = CH_d;
                d1 = CH_L;
                d0 = CH_E;
            end

            S_AUTO_LOCK: begin
                d3 = CH_A;
                d2 = CH_u;
                d1 = CH_t;
                d0 = CH_o;
            end

            S_AUTO_TRACK: begin
                d3 = CH_A;
                d2 = CH_DASH;
                if (moving_el && moving_az) begin
                    d1 = el_char;
                    d0 = az_char;
                end else if (moving_el) begin
                    d1 = el_char;
                    d0 = CH_BLANK;
                end else if (moving_az) begin
                    d1 = az_char;
                    d0 = CH_BLANK;
                end else begin
                    d1 = CH_DASH;
                    d0 = CH_BLANK;
                end
            end

            S_MANUAL: begin
                if (!moving) begin
                    d3 = CH_n;
                    d2 = CH_A;
                    d1 = CH_n;
                    d0 = CH_BLANK;
                end else begin
                    d3 = CH_n;
                    d2 = CH_DASH;
                    if (moving_el && moving_az) begin
                        d1 = el_char;
                        d0 = az_char;
                    end else if (moving_el) begin
                        d1 = el_char;
                        d0 = CH_BLANK;
                    end else begin
                        d1 = az_char;
                        d0 = CH_BLANK;
                    end
                end
            end

            default: begin
                d3 = CH_BLANK;
                d2 = CH_BLANK;
                d1 = CH_BLANK;
                d0 = CH_BLANK;
            end
        endcase
    end

    // Refresh counter (~190 Hz full 4-digit scan at 100 MHz)
    reg [18:0] refresh_cnt;
    always @(posedge clk) begin
        if (rst)
            refresh_cnt <= 19'd0;
        else
            refresh_cnt <= refresh_cnt + 19'd1;
    end

    wire [1:0] digit_sel = refresh_cnt[18:17];

    always @(*) begin
        case (digit_sel)
            2'b00: begin an = 4'b1110; seg = d0; end
            2'b01: begin an = 4'b1101; seg = d1; end
            2'b10: begin an = 4'b1011; seg = d2; end
            2'b11: begin an = 4'b0111; seg = d3; end
        endcase
    end
endmodule
