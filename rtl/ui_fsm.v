// =============================================================================
// Module Name: ui_fsm
// Description: User Interface State Machine for the Digital Clock.
//              Navigates UI modes (VIEW, SET TIME, SET ALARM, FORMAT) via MODE button.
//              Generates control signals for setting values and formatting.
// =============================================================================

`timescale 1ns / 1ps

module ui_fsm (
    input  wire clk,                     // System clock
    input  wire rst_n,                   // Active-low reset
    
    // Conditioned push-button pulses
    input  wire mode_pulse,              // Transition between modes
    input  wire up_pulse,                // Increment selected register
    input  wire down_pulse,              // Decrement selected register
    input  wire alarm_en_pulse,          // Toggle alarm enable status
    input  wire ring_en,                 // High when alarm is ringing
    
    // Status Outputs to control registers and displays
    output reg  [2:0] state,             // Current UI state
    output reg        freeze_time,       // Freeze time core counter for setting
    output reg        set_alarm_mode,    // Active during alarm setting state
    output reg        show_alarm_time,   // Mux select to display alarm time instead of current time
    output reg        blink_hr,          // Tells display mux to blink hours digits
    output reg        blink_min,         // Tells display mux to blink minutes digits
    output reg        hr_mode_12_24,     // 0 = 24h format, 1 = 12h format
    output reg        alarm_en,          // High if alarm is enabled
    output reg        disp_sec_mode,     // High to show MM:SS, Low to show HH:MM

    // Command pulses to Time Core and Alarm FSM
    output reg        inc_hr_pulse,
    output reg        dec_hr_pulse,
    output reg        inc_min_pulse,
    output reg        dec_min_pulse,
    
    output reg        inc_alarm_hr_pulse,
    output reg        dec_alarm_hr_pulse,
    output reg        inc_alarm_min_pulse,
    output reg        dec_alarm_min_pulse,
    
    // Command pulses for Stopwatch
    output reg        show_stopwatch,
    output reg        sw_start_stop_pulse,
    output reg        sw_reset_pulse
);

    // State definition
    localparam STATE_VIEW_TIME  = 3'd0;
    localparam STATE_SET_TIME_HH = 3'd1;
    localparam STATE_SET_TIME_MM = 3'd2;
    localparam STATE_VIEW_ALARM  = 3'd3;
    localparam STATE_SET_ALARM_HH = 3'd4;
    localparam STATE_SET_ALARM_MM = 3'd5;
    localparam STATE_FORMAT_SET   = 3'd6;
    localparam STATE_STOPWATCH    = 3'd7;

    // UI State Register Transition
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= STATE_VIEW_TIME;
        end else if (mode_pulse && !ring_en) begin
            if (state == STATE_STOPWATCH) begin
                state <= STATE_VIEW_TIME;
            end else begin
                state <= state + 1'b1;
            end
        end
    end

    // Toggle Alarm Enable
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            alarm_en <= 1'b0;
        end else if (alarm_en_pulse && !ring_en) begin
            alarm_en <= ~alarm_en;
        end
    end

    // Toggle 12/24-hour mode or HH:MM vs MM:SS view mode
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hr_mode_12_24 <= 1'b0; // Default: 24-hour mode
            disp_sec_mode <= 1'b0; // Default: Display HH:MM
        end else begin
            if (state == STATE_FORMAT_SET && (up_pulse || down_pulse) && !ring_en) begin
                hr_mode_12_24 <= ~hr_mode_12_24;
            end
            if (state == STATE_VIEW_TIME && up_pulse && !ring_en) begin
                disp_sec_mode <= ~disp_sec_mode; // Toggle showing seconds
            end
        end
    end

    // Outputs and signal routing based on state
    always @(*) begin
        // Default assignments
        freeze_time         = 1'b0;
        set_alarm_mode      = 1'b0;
        show_alarm_time     = 1'b0;
        show_stopwatch      = 1'b0;
        blink_hr            = 1'b0;
        blink_min           = 1'b0;
        
        inc_hr_pulse        = 1'b0;
        dec_hr_pulse        = 1'b0;
        inc_min_pulse       = 1'b0;
        dec_min_pulse       = 1'b0;
        
        inc_alarm_hr_pulse  = 1'b0;
        dec_alarm_hr_pulse  = 1'b0;
        inc_alarm_min_pulse = 1'b0;
        dec_alarm_min_pulse = 1'b0;
        
        sw_start_stop_pulse = 1'b0;
        sw_reset_pulse      = 1'b0;

        case (state)
            STATE_VIEW_TIME: begin
                // Normal running state
            end
            
            STATE_SET_TIME_HH: begin
                freeze_time  = 1'b1;
                blink_hr     = 1'b1;
                inc_hr_pulse = up_pulse;
                dec_hr_pulse = down_pulse;
            end
            
            STATE_SET_TIME_MM: begin
                freeze_time   = 1'b1;
                blink_min     = 1'b1;
                inc_min_pulse = up_pulse;
                dec_min_pulse = down_pulse;
            end
            
            STATE_VIEW_ALARM: begin
                show_alarm_time = 1'b1;
            end
            
            STATE_SET_ALARM_HH: begin
                show_alarm_time    = 1'b1;
                set_alarm_mode     = 1'b1;
                blink_hr           = 1'b1;
                inc_alarm_hr_pulse = up_pulse;
                dec_alarm_hr_pulse = down_pulse;
            end
            
            STATE_SET_ALARM_MM: begin
                show_alarm_time     = 1'b1;
                set_alarm_mode      = 1'b1;
                blink_min           = 1'b1;
                inc_alarm_min_pulse = up_pulse;
                dec_alarm_min_pulse = down_pulse;
            end
            
            STATE_FORMAT_SET: begin
                // Displays the format setting mode (visual cue, e.g. blink all)
                blink_hr  = 1'b1;
                blink_min = 1'b1;
            end
            
            STATE_STOPWATCH: begin
                show_stopwatch      = 1'b1;
                sw_start_stop_pulse = up_pulse;
                sw_reset_pulse      = down_pulse;
            end
            
            default: ;
        endcase
    end

endmodule
