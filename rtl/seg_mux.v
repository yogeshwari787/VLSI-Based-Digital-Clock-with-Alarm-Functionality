// =============================================================================
// Module Name: seg_mux
// Description: Multi-digit seven-segment display driver (Active-Low Common Anode).
//              Multiplexes 4 digits at 250 Hz refresh rate using the 1 kHz tick.
//              Supports blinking specific fields during time/alarm setting.
// =============================================================================

`timescale 1ns / 1ps

module seg_mux (
    input  wire clk,                 // System clock
    input  wire rst_n,               // Active-low reset
    input  wire tick_1khz,           // 1 kHz clock enable tick
    
    // Real-time clock core hours for night dimming logic
    input  wire [3:0] curr_hr_tens,
    input  wire [3:0] curr_hr_ones,

    // Time digits (BCD)
    input  wire [3:0] hr_tens,
    input  wire [3:0] hr_ones,
    input  wire [3:0] min_tens,
    input  wire [3:0] min_ones,
    input  wire [3:0] sec_tens,
    input  wire [3:0] sec_ones,
    
    // Configuration & control
    input  wire disp_mode,           // 0 = Display HH:MM, 1 = Display MM:SS
    input  wire blink_hr,            // Blink hours digits
    input  wire blink_min,           // Blink minutes digits
    input  wire pm_flag,             // PM indicator flag
    input  wire alarm_en,            // Alarm enabled status
    
    // Outputs to physical 7-segment display
    output reg  [6:0] seg,           // Seven segments: A, B, C, D, E, F, G (Active Low)
    output reg  [3:0] an,            // Anodes: AN3, AN2, AN1, AN0 (Active Low)
    output reg        dp,            // Decimal point (Active Low)
    output wire       colon          // Center colon output (Active Low)
);

    // Multiplexer Counter: 0 to 3 to select digit
    reg [1:0] digit_sel;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            digit_sel <= 2'b00;
        end else if (tick_1khz) begin
            digit_sel <= digit_sel + 1'b1;
        end
    end

    // Blink generator (2 Hz rate: 250ms ON, 250ms OFF)
    reg [7:0] blink_cnt;
    reg       blink_state; // 1 = ON (visible), 0 = OFF (blanked)

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            blink_cnt   <= 0;
            blink_state <= 1'b1;
        end else if (tick_1khz) begin
            if (blink_cnt >= 249) begin
                blink_cnt   <= 0;
                blink_state <= ~blink_state;
            end else begin
                blink_cnt   <= blink_cnt + 1'b1;
            end
        end
    end

    // Colon blinker (1 Hz rate: 500ms ON, 500ms OFF)
    reg [8:0] colon_cnt;
    reg       colon_state;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            colon_cnt   <= 0;
            colon_state <= 1'b0;
        end else if (tick_1khz) begin
            if (colon_cnt >= 499) begin
                colon_cnt   <= 0;
                colon_state <= ~colon_state;
            end else begin
                colon_cnt   <= colon_cnt + 1'b1;
            end
        end
    end

    // PWM Generator for Seven Segment Dimming (100 Hz, 10 steps)
    // 10 steps = 10 ms. Count using the 1 kHz tick.
    reg [3:0] pwm_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pwm_cnt <= 0;
        end else if (tick_1khz) begin
            if (pwm_cnt >= 9) begin
                pwm_cnt <= 0;
            end else begin
                pwm_cnt <= pwm_cnt + 1'b1;
            end
        end
    end

    // Night detection logic: Dim between 22:00 (10 PM) and 06:00 (6 AM)
    wire [5:0] real_hr = (curr_hr_tens * 10) + curr_hr_ones;
    wire is_night = (real_hr >= 22) || (real_hr < 6);

    // PWM active: 100% duty cycle during day, 20% duty cycle (2/10 steps) at night
    wire pwm_active = !is_night || (pwm_cnt < 2);

    // Select current digit value and blink control
    reg [3:0] active_digit;
    reg       blank_digit;

    always @(*) begin
        blank_digit  = 1'b0;
        active_digit = 4'd0;
        an           = 4'b1111; // Default to OFF (for inactive PWM cycles)
        
        if (pwm_active) begin
            case (digit_sel)
                2'b11: begin // Leftmost digit (Digit 3)
                    an = 4'b0111;
                    active_digit = disp_mode ? min_tens : hr_tens;
                    if (!disp_mode && blink_hr && !blink_state) begin
                        blank_digit = 1'b1;
                    end else if (disp_mode && blink_min && !blink_state) begin
                        blank_digit = 1'b1;
                    end
                end
                2'b10: begin // Second digit (Digit 2)
                    an = 4'b1011;
                    active_digit = disp_mode ? min_ones : hr_ones;
                    if (!disp_mode && blink_hr && !blink_state) begin
                        blank_digit = 1'b1;
                    end else if (disp_mode && blink_min && !blink_state) begin
                        blank_digit = 1'b1;
                    end
                end
                2'b01: begin // Third digit (Digit 1)
                    an = 4'b1101;
                    active_digit = disp_mode ? sec_tens : min_tens;
                    if (!disp_mode && blink_min && !blink_state) begin
                        blank_digit = 1'b1;
                    end
                end
                2'b00: begin // Rightmost digit (Digit 0)
                    an = 4'b1110;
                    active_digit = disp_mode ? sec_ones : min_ones;
                    if (!disp_mode && blink_min && !blink_state) begin
                        blank_digit = 1'b1;
                    end
                end
            endcase
        end
    end

    // Seven-Segment Active-Low Decoder (A-G layout)
    // Segment layout: A=0, B=1, C=2, D=3, E=4, F=5, G=6
    always @(*) begin
        if (blank_digit) begin
            seg = 7'b1111111; // All segments OFF
        end else begin
            case (active_digit)
                4'd0:    seg = 7'b1000000; // 0
                4'd1:    seg = 7'b1111001; // 1
                4'd2:    seg = 7'b0100100; // 2
                4'd3:    seg = 7'b0110000; // 3
                4'd4:    seg = 7'b0011001; // 4
                4'd5:    seg = 7'b0010010; // 5
                4'd6:    seg = 7'b0000010; // 6
                4'd7:    seg = 7'b1111000; // 7
                4'd8:    seg = 7'b0000000; // 8
                4'd9:    seg = 7'b0010000; // 9
                default: seg = 7'b1111111; // OFF
            endcase
        end
    end

    // Decimal Point control (uses DP on Digit 0 for PM, and DP on Digit 3 for Alarm ON status)
    always @(*) begin
        dp = 1'b1; // Default OFF (Active Low)
        if (digit_sel == 2'b00 && pm_flag) begin
            dp = 1'b0; // Light up DP on digit 0 for PM
        end else if (digit_sel == 2'b11 && alarm_en) begin
            dp = 1'b0; // Light up DP on digit 3 when Alarm is enabled globally
        end
    end

endmodule
