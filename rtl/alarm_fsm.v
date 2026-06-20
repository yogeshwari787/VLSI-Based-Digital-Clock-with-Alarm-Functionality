// =============================================================================
// Module Name: alarm_fsm
// Description: Alarm controller featuring setting registers, BCD comparator,
//              and a state machine for IDLE, RINGING, and SNOOZED states.
//              Implements a 60-second auto-stop and 5-minute snooze calculations.
// =============================================================================

`timescale 1ns / 1ps

module alarm_fsm (
    input  wire clk,                     // System clock
    input  wire rst_n,                   // Active-low reset
    input  wire tick_1khz,               // 1 kHz tick
    
    // Core Clock Input (24h BCD format)
    input  wire [3:0] curr_hr_tens,
    input  wire [3:0] curr_hr_ones,
    input  wire [3:0] curr_min_tens,
    input  wire [3:0] curr_min_ones,
    input  wire [3:0] curr_sec_tens,
    input  wire [3:0] curr_sec_ones,
    
    // User Controls
    input  wire alarm_en,                // Enable alarm switch/button
    input  wire snooze_pulse,            // Snooze button pulse
    input  wire stop_pulse,              // Stop button pulse
    input  wire inc_alarm_hr_pulse,      // UI setting increment hour pulse
    input  wire dec_alarm_hr_pulse,      // UI setting decrement hour pulse
    input  wire inc_alarm_min_pulse,     // UI setting increment minute pulse
    input  wire dec_alarm_min_pulse,     // UI setting decrement minute pulse
    input  wire set_alarm_mode,          // Active when UI is setting alarm

    // Alarm Registers for UI Display
    output reg  [3:0] alarm_hr_tens,
    output reg  [3:0] alarm_hr_ones,
    output reg  [3:0] alarm_min_tens,
    output reg  [3:0] alarm_min_ones,
    
    // Status output
    output reg        ring_en            // Drives the buzzer output
);

    // State Encoding
    localparam STATE_IDLE    = 2'b00;
    localparam STATE_RINGING = 2'b01;
    localparam STATE_SNOOZED = 2'b10;

    reg [1:0] state, next_state;

    // Snooze Time BCD registers
    reg [3:0] snooze_hr_tens;
    reg [3:0] snooze_hr_ones;
    reg [3:0] snooze_min_tens;
    reg [3:0] snooze_min_ones;

    // Alarm setting logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            alarm_hr_tens  <= 4'd0;
            alarm_hr_ones  <= 4'd6; // Default alarm: 06:00
            alarm_min_tens <= 4'd0;
            alarm_min_ones <= 4'd0;
        end else if (set_alarm_mode) begin
            // Increment/Decrement alarm minutes
            if (inc_alarm_min_pulse) begin
                if (alarm_min_ones == 4'd9) begin
                    alarm_min_ones <= 4'd0;
                    if (alarm_min_tens == 4'd5) begin
                        alarm_min_tens <= 4'd0;
                    end else begin
                        alarm_min_tens <= alarm_min_tens + 1'b1;
                    end
                end else begin
                    alarm_min_ones <= alarm_min_ones + 1'b1;
                end
            end else if (dec_alarm_min_pulse) begin
                if (alarm_min_ones == 4'd0) begin
                    alarm_min_ones <= 4'd9;
                    if (alarm_min_tens == 4'd0) begin
                        alarm_min_tens <= 4'd5;
                    end else begin
                        alarm_min_tens <= alarm_min_tens - 1'b1;
                    end
                end else begin
                    alarm_min_ones <= alarm_min_ones - 1'b1;
                end
            end
            
            // Increment/Decrement alarm hours
            if (inc_alarm_hr_pulse) begin
                if (alarm_hr_tens == 4'd2 && alarm_hr_ones == 4'd3) begin
                    alarm_hr_tens <= 4'd0;
                    alarm_hr_ones <= 4'd0;
                end else if (alarm_hr_ones == 4'd9) begin
                    alarm_hr_ones <= 4'd0;
                    alarm_hr_tens <= alarm_hr_tens + 1'b1;
                end else begin
                    alarm_hr_ones <= alarm_hr_ones + 1'b1;
                end
            end else if (dec_alarm_hr_pulse) begin
                if (alarm_hr_tens == 4'd0 && alarm_hr_ones == 4'd0) begin
                    alarm_hr_tens <= 4'd2;
                    alarm_hr_ones <= 4'd3;
                end else if (alarm_hr_ones == 4'd0) begin
                    alarm_hr_ones <= 4'd9;
                    alarm_hr_tens <= alarm_hr_tens - 1'b1;
                end else begin
                    alarm_hr_ones <= alarm_hr_ones - 1'b1;
                end
            end
        end
    end

    // Helper wires for time comparison
    wire alarm_match;
    wire snooze_match;

    assign alarm_match  = (curr_hr_tens  == alarm_hr_tens)  && 
                          (curr_hr_ones  == alarm_hr_ones)  && 
                          (curr_min_tens == alarm_min_tens) && 
                          (curr_min_ones == alarm_min_ones) && 
                          (curr_sec_tens == 4'd0)           && 
                          (curr_sec_ones == 4'd0);

    assign snooze_match = (curr_hr_tens  == snooze_hr_tens)  && 
                          (curr_hr_ones  == snooze_hr_ones)  && 
                          (curr_min_tens == snooze_min_tens) && 
                          (curr_min_ones == snooze_min_ones) && 
                          (curr_sec_tens == 4'd0)            && 
                          (curr_sec_ones == 4'd0);

    // Auto-stop detection: Ringing state ends after 60 seconds (when seconds roll back to 0)
    // or when the second counters reach 59.
    wire auto_stop;
    assign auto_stop = (curr_sec_tens == 4'd5) && (curr_sec_ones == 4'd9);

    // Snooze Time Calculations (adds 5 minutes to current time)
    reg [5:0] s_min;
    reg [5:0] s_hr;

    // FSM State transitions
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state           <= STATE_IDLE;
            snooze_hr_tens  <= 4'd0;
            snooze_hr_ones  <= 4'd0;
            snooze_min_tens <= 4'd0;
            snooze_min_ones <= 4'd0;
        end else begin
            state <= next_state;
            
            // Capture snooze target time when user hits snooze during ringing
            if (state == STATE_RINGING && snooze_pulse && alarm_en) begin
                s_min = (curr_min_tens * 10 + curr_min_ones) + 5;
                s_hr  = (curr_hr_tens * 10 + curr_hr_ones);
                if (s_min >= 60) begin
                    s_min = s_min - 60;
                    s_hr  = s_hr + 1;
                    if (s_hr >= 24) begin
                        s_hr = 0;
                    end
                end
                snooze_min_tens <= s_min / 10;
                snooze_min_ones <= s_min % 10;
                snooze_hr_tens  <= s_hr / 10;
                snooze_hr_ones  <= s_hr % 10;
            end
        end
    end

    // Next State Logic
    always @(*) begin
        next_state = state;
        case (state)
            STATE_IDLE: begin
                // Transition to ringing if alarm is enabled, not in set mode, and time matches
                if (alarm_en && !set_alarm_mode && alarm_match) begin
                    next_state = STATE_RINGING;
                end
            end
            
            STATE_RINGING: begin
                // Disable alarm immediately if alarm switch is turned off, or stop pressed
                if (!alarm_en || stop_pulse) begin
                    next_state = STATE_IDLE;
                end else if (snooze_pulse) begin
                    next_state = STATE_SNOOZED;
                end else if (auto_stop) begin
                    next_state = STATE_IDLE;
                end
            end
            
            STATE_SNOOZED: begin
                // Disable alarm or stop snooze if switch is turned off, or stop pressed
                if (!alarm_en || stop_pulse) begin
                    next_state = STATE_IDLE;
                end else if (snooze_match) begin
                    next_state = STATE_RINGING;
                end
            end
            
            default: next_state = STATE_IDLE;
        endcase
    end

    // Output logic
    always @(*) begin
        ring_en = (state == STATE_RINGING) && alarm_en;
    end

endmodule
