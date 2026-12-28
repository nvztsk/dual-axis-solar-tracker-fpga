`timescale 1ns / 1ps

// HD44780 16x2 Parallel LCD Driver (4-bit mode, Write-Only: RW tied to GND)
// Displays:
//   Line 1: "MODE: IDLE      " / "MODE: AUTO TRACK" / "MODE: AUTO LOCK " / "MODE: MANUAL    "
//   Line 2: "AZ:090   EL:090 " (live azimuth & elevation angles)
module lcd16x2_driver #(
    parameter integer CLK_FREQ_HZ = 100_000_000
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [1:0] fsm_state,  // 00:IDLE, 01:AUTO_TRACK, 10:AUTO_LOCK, 11:MANUAL
    input  wire [7:0] angle_az,   // 0..180
    input  wire [7:0] angle_el,   // 15..165
    output reg        lcd_rs,     // LCD Pin 4 (RS)
    output reg        lcd_e,      // LCD Pin 6 (E)
    output reg  [3:0] lcd_d       // LCD Pins 14..11 ({D7, D6, D5, D4})
);
    // Timing constants at 100 MHz (10 ns per tick)
    localparam [23:0] T_PWR_WAIT  = 24'd5_000_000;   // 50 ms power-on wait
    localparam [23:0] T_SETUP     = 24'd200;         // 2 us setup
    localparam [23:0] T_EN_PULSE  = 24'd500;         // 5 us enable high/low
    localparam [23:0] T_NIB_GAP   = 24'd5_000;       // 50 us between nibbles
    localparam [23:0] T_CMD_SHORT = 24'd10_000;      // 100 us standard command/char
    localparam [23:0] T_CMD_1MS   = 24'd100_000;     // 1 ms init command
    localparam [23:0] T_CMD_5MS   = 24'd500_000;     // 5 ms init / clear display
    localparam [23:0] T_REFRESH   = 24'd10_000_000;  // 100 ms between refreshes (10 Hz)

    // Snapshot values at start of each screen refresh
    reg [1:0] snap_state;
    reg [7:0] snap_az;
    reg [7:0] snap_el;

    // Convert 0..180 angle to 3 ASCII decimal digits (no hardware divider)
    reg [3:0] az_h, az_t, az_o;
    reg [3:0] el_h, el_t, el_o;
    reg [7:0] az_rem, el_rem;

    always @(*) begin
        // Azimuth BCD
        if (snap_az >= 8'd100) begin
            az_h   = 4'd1;
            az_rem = snap_az - 8'd100;
        end else begin
            az_h   = 4'd0;
            az_rem = snap_az;
        end

        if      (az_rem >= 8'd90) begin az_t = 4'd9; az_o = az_rem - 8'd90; end
        else if (az_rem >= 8'd80) begin az_t = 4'd8; az_o = az_rem - 8'd80; end
        else if (az_rem >= 8'd70) begin az_t = 4'd7; az_o = az_rem - 8'd70; end
        else if (az_rem >= 8'd60) begin az_t = 4'd6; az_o = az_rem - 8'd60; end
        else if (az_rem >= 8'd50) begin az_t = 4'd5; az_o = az_rem - 8'd50; end
        else if (az_rem >= 8'd40) begin az_t = 4'd4; az_o = az_rem - 8'd40; end
        else if (az_rem >= 8'd30) begin az_t = 4'd3; az_o = az_rem - 8'd30; end
        else if (az_rem >= 8'd20) begin az_t = 4'd2; az_o = az_rem - 8'd20; end
        else if (az_rem >= 8'd10) begin az_t = 4'd1; az_o = az_rem - 8'd10; end
        else                      begin az_t = 4'd0; az_o = az_rem[3:0];    end

        // Elevation BCD
        if (snap_el >= 8'd100) begin
            el_h   = 4'd1;
            el_rem = snap_el - 8'd100;
        end else begin
            el_h   = 4'd0;
            el_rem = snap_el;
        end

        if      (el_rem >= 8'd90) begin el_t = 4'd9; el_o = el_rem - 8'd90; end
        else if (el_rem >= 8'd80) begin el_t = 4'd8; el_o = el_rem - 8'd80; end
        else if (el_rem >= 8'd70) begin el_t = 4'd7; el_o = el_rem - 8'd70; end
        else if (el_rem >= 8'd60) begin el_t = 4'd6; el_o = el_rem - 8'd60; end
        else if (el_rem >= 8'd50) begin el_t = 4'd5; el_o = el_rem - 8'd50; end
        else if (el_rem >= 8'd40) begin el_t = 4'd4; el_o = el_rem - 8'd40; end
        else if (el_rem >= 8'd30) begin el_t = 4'd3; el_o = el_rem - 8'd30; end
        else if (el_rem >= 8'd20) begin el_t = 4'd2; el_o = el_rem - 8'd20; end
        else if (el_rem >= 8'd10) begin el_t = 4'd1; el_o = el_rem - 8'd10; end
        else                      begin el_t = 4'd0; el_o = el_rem[3:0];    end
    end

    // Step lookup: determines RS, data byte, single-nibble flag, and post-delay
    reg [5:0]  step;
    reg        next_rs;
    reg [7:0]  next_byte;
    reg        next_single;
    reg [23:0] next_wait;

    always @(*) begin
        next_rs     = 1'b0;
        next_byte   = 8'h20; // space
        next_single = 1'b0;
        next_wait   = T_CMD_SHORT;

        case (step)
            // --- Initialization sequence ---
            6'd0: begin next_rs = 1'b0; next_byte = 8'h30; next_single = 1'b1; next_wait = T_CMD_5MS; end
            6'd1: begin next_rs = 1'b0; next_byte = 8'h30; next_single = 1'b1; next_wait = T_CMD_1MS; end
            6'd2: begin next_rs = 1'b0; next_byte = 8'h30; next_single = 1'b1; next_wait = T_CMD_1MS; end
            6'd3: begin next_rs = 1'b0; next_byte = 8'h20; next_single = 1'b1; next_wait = T_CMD_1MS; end
            6'd4: begin next_rs = 1'b0; next_byte = 8'h28; next_single = 1'b0; next_wait = T_CMD_1MS; end // 4-bit, 2 lines
            6'd5: begin next_rs = 1'b0; next_byte = 8'h0C; next_single = 1'b0; next_wait = T_CMD_1MS; end // Display ON
            6'd6: begin next_rs = 1'b0; next_byte = 8'h06; next_single = 1'b0; next_wait = T_CMD_1MS; end // Entry mode
            6'd7: begin next_rs = 1'b0; next_byte = 8'h01; next_single = 1'b0; next_wait = T_CMD_5MS; end // Clear

            // --- Line 1: Cursor to 0x00 ---
            6'd8: begin next_rs = 1'b0; next_byte = 8'h80; next_wait = T_CMD_SHORT; end

            // "MODE: " (cols 0..5)
            6'd9:  begin next_rs = 1'b1; next_byte = "M"; end
            6'd10: begin next_rs = 1'b1; next_byte = "O"; end
            6'd11: begin next_rs = 1'b1; next_byte = "D"; end
            6'd12: begin next_rs = 1'b1; next_byte = "E"; end
            6'd13: begin next_rs = 1'b1; next_byte = ":"; end
            6'd14: begin next_rs = 1'b1; next_byte = " "; end

            // Mode text (cols 6..15 -> 10 chars)
            6'd15: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b00: next_byte = "I";
                    2'b01: next_byte = "A";
                    2'b10: next_byte = "A";
                    2'b11: next_byte = "M";
                endcase
            end
            6'd16: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b00: next_byte = "D";
                    2'b01: next_byte = "U";
                    2'b10: next_byte = "U";
                    2'b11: next_byte = "A";
                endcase
            end
            6'd17: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b00: next_byte = "L";
                    2'b01: next_byte = "T";
                    2'b10: next_byte = "T";
                    2'b11: next_byte = "N";
                endcase
            end
            6'd18: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b00: next_byte = "E";
                    2'b01: next_byte = "O";
                    2'b10: next_byte = "O";
                    2'b11: next_byte = "U";
                endcase
            end
            6'd19: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b00: next_byte = " ";
                    2'b01: next_byte = " ";
                    2'b10: next_byte = " ";
                    2'b11: next_byte = "A";
                endcase
            end
            6'd20: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b00: next_byte = " ";
                    2'b01: next_byte = "T";
                    2'b10: next_byte = "L";
                    2'b11: next_byte = "L";
                endcase
            end
            6'd21: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b01: next_byte = "R";
                    2'b10: next_byte = "O";
                    default: next_byte = " ";
                endcase
            end
            6'd22: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b01: next_byte = "A";
                    2'b10: next_byte = "C";
                    default: next_byte = " ";
                endcase
            end
            6'd23: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b01: next_byte = "C";
                    2'b10: next_byte = "K";
                    default: next_byte = " ";
                endcase
            end
            6'd24: begin
                next_rs = 1'b1;
                case (snap_state)
                    2'b01: next_byte = "K";
                    default: next_byte = " ";
                endcase
            end

            // --- Line 2: Cursor to 0x40 ---
            6'd25: begin next_rs = 1'b0; next_byte = 8'hC0; next_wait = T_CMD_SHORT; end

            // "AZ:xxx   EL:xxx "
            6'd26: begin next_rs = 1'b1; next_byte = "A"; end
            6'd27: begin next_rs = 1'b1; next_byte = "Z"; end
            6'd28: begin next_rs = 1'b1; next_byte = ":"; end
            6'd29: begin next_rs = 1'b1; next_byte = 8'h30 + {4'd0, az_h}; end
            6'd30: begin next_rs = 1'b1; next_byte = 8'h30 + {4'd0, az_t}; end
            6'd31: begin next_rs = 1'b1; next_byte = 8'h30 + {4'd0, az_o}; end
            6'd32: begin next_rs = 1'b1; next_byte = " "; end
            6'd33: begin next_rs = 1'b1; next_byte = " "; end
            6'd34: begin next_rs = 1'b1; next_byte = " "; end
            6'd35: begin next_rs = 1'b1; next_byte = "E"; end
            6'd36: begin next_rs = 1'b1; next_byte = "L"; end
            6'd37: begin next_rs = 1'b1; next_byte = ":"; end
            6'd38: begin next_rs = 1'b1; next_byte = 8'h30 + {4'd0, el_h}; end
            6'd39: begin next_rs = 1'b1; next_byte = 8'h30 + {4'd0, el_t}; end
            6'd40: begin next_rs = 1'b1; next_byte = 8'h30 + {4'd0, el_o}; end
            6'd41: begin next_rs = 1'b1; next_byte = " "; next_wait = T_REFRESH; end

            default: begin next_rs = 1'b0; next_byte = 8'h80; next_wait = T_CMD_SHORT; end
        endcase
    end

    // Transfer Sub-FSM
    localparam [2:0] ST_PWR_WAIT  = 3'd0;
    localparam [2:0] ST_LOAD      = 3'd1;
    localparam [2:0] ST_SETUP     = 3'd2;
    localparam [2:0] ST_EN_HI     = 3'd3;
    localparam [2:0] ST_EN_LO     = 3'd4;
    localparam [2:0] ST_NIB_GAP   = 3'd5;
    localparam [2:0] ST_POST_WAIT = 3'd6;

    reg [2:0]  st;
    reg [23:0] timer;
    reg        cur_rs;
    reg [7:0]  cur_byte;
    reg        cur_single;
    reg [23:0] cur_post_wait;
    reg        nib_phase; // 0 = high nibble, 1 = low nibble

    always @(posedge clk) begin
        if (rst) begin
            st            <= ST_PWR_WAIT;
            timer         <= 24'd0;
            step          <= 6'd0;
            lcd_rs        <= 1'b0;
            lcd_e         <= 1'b0;
            lcd_d         <= 4'd0;
            cur_rs        <= 1'b0;
            cur_byte      <= 8'd0;
            cur_single    <= 1'b0;
            cur_post_wait <= T_CMD_SHORT;
            nib_phase     <= 1'b0;
            snap_state    <= 2'b00;
            snap_az       <= 8'd90;
            snap_el       <= 8'd90;
        end else begin
            case (st)
                ST_PWR_WAIT: begin
                    lcd_rs <= 1'b0;
                    lcd_e  <= 1'b0;
                    lcd_d  <= 4'd0;
                    if (timer >= T_PWR_WAIT) begin
                        timer <= 24'd0;
                        step  <= 6'd0;
                        st    <= ST_LOAD;
                    end else begin
                        timer <= timer + 24'd1;
                    end
                end

                ST_LOAD: begin
                    if (step == 6'd8) begin
                        snap_state <= fsm_state;
                        snap_az    <= angle_az;
                        snap_el    <= angle_el;
                    end
                    cur_rs        <= next_rs;
                    cur_byte      <= next_byte;
                    cur_single    <= next_single;
                    cur_post_wait <= next_wait;
                    nib_phase     <= 1'b0;
                    timer         <= 24'd0;
                    st            <= ST_SETUP;
                end

                ST_SETUP: begin
                    lcd_rs <= cur_rs;
                    lcd_d  <= (nib_phase == 1'b0) ? cur_byte[7:4] : cur_byte[3:0];
                    lcd_e  <= 1'b0;
                    if (timer >= T_SETUP) begin
                        timer <= 24'd0;
                        st    <= ST_EN_HI;
                    end else begin
                        timer <= timer + 24'd1;
                    end
                end

                ST_EN_HI: begin
                    lcd_e <= 1'b1;
                    if (timer >= T_EN_PULSE) begin
                        timer <= 24'd0;
                        st    <= ST_EN_LO;
                    end else begin
                        timer <= timer + 24'd1;
                    end
                end

                ST_EN_LO: begin
                    lcd_e <= 1'b0;
                    if (timer >= T_EN_PULSE) begin
                        timer <= 24'd0;
                        if (!cur_single && (nib_phase == 1'b0)) begin
                            nib_phase <= 1'b1;
                            st        <= ST_NIB_GAP;
                        end else begin
                            st        <= ST_POST_WAIT;
                        end
                    end else begin
                        timer <= timer + 24'd1;
                    end
                end

                ST_NIB_GAP: begin
                    if (timer >= T_NIB_GAP) begin
                        timer <= 24'd0;
                        st    <= ST_SETUP;
                    end else begin
                        timer <= timer + 24'd1;
                    end
                end

                ST_POST_WAIT: begin
                    if (timer >= cur_post_wait) begin
                        timer <= 24'd0;
                        if (step == 6'd41)
                            step <= 6'd8;
                        else
                            step <= step + 6'd1;
                        st <= ST_LOAD;
                    end else begin
                        timer <= timer + 24'd1;
                    end
                end

                default: st <= ST_PWR_WAIT;
            endcase
        end
    end
endmodule
