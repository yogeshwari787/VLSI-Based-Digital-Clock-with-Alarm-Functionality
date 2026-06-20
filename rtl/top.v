// =============================================================================
// Module Name: top
// Description: Top-level module for the Digital Clock with Alarm.
//              Integrates clk_en, debounce_sync, time_core, alarm_fsm,
//              buzzer, seg_mux, and ui_fsm. Targets common-anode 7-segment displays
//              and physical buzzer outputs.
// =============================================================================

`timescale 1ns / 1ps

module top #(
    parameter CLK_FREQ  = 50000000,  // System Clock frequency: 50 MHz
    parameter TICK_FREQ = 1000       // Tick frequency: 1 kHz (for scanning and debounce)
)(
    input  wire       clk,           // 50 MHz board clock
    input  wire       rst_n,         // Active-low asynchronous reset (CPU RESET button)
    
    // Push buttons
    input  wire       btn_mode,      // Menu navigation
    input  wire       btn_up,        // Increment / toggle seconds view
    input  wire       btn_down,      // Decrement
    input  wire       btn_alarm_en,  // Enable/disable alarm toggle
    input  wire       btn_snooze,    // Snooze alarm
    
    // Physical Outputs
    output wire [6:0] seg,           // 7-segment active-low cathodes (CA, CB, CC, CD, CE, CF, CG)
    output wire [7:0] an,            // 7-segment active-low digit select anodes (AN7 to AN0)
    output wire       dp,            // 7-segment active-low decimal point
    output wire       colon,         // Active-low center colon
    output wire       buzzer_out,    // Pulse-width modulated tone output to piezo speaker
    output wire       led_alarm,     // LED indicating if the alarm is globally enabled
    output wire       led_snooze,    // LED indicating if the alarm is currently snoozed
    output wire       aud_sd         // Audio shutdown pin (high to enable Nexys A7 audio)
);

    // =========================================================================
    // 1. Clock Enable Tick Generator
    // =========================================================================
    wire tick_1khz;
    clk_en #(
        .INPUT_FREQ(CLK_FREQ),
        .TICK_FREQ(TICK_FREQ)
    ) clk_div_inst (
        .clk(clk),
        .rst_n(rst_n),
        .tick(tick_1khz)
    );

    // =========================================================================
    // 2. Debouncing and Synchronization for Push-Buttons
    // =========================================================================
    wire mode_pulse, up_pulse, down_pulse, alarm_en_pulse, snooze_pulse;
    wire mode_lvl, up_lvl, down_lvl, alarm_en_lvl, snooze_lvl;

    debounce_sync #(.DEBOUNCE_LIMIT(20)) db_mode (
        .clk(clk), .rst_n(rst_n), .tick_1khz(tick_1khz), .button_in(btn_mode),
        .debounced_level(mode_lvl), .pulse_out(mode_pulse)
    );

    debounce_sync #(.DEBOUNCE_LIMIT(20)) db_up (
        .clk(clk), .rst_n(rst_n), .tick_1khz(tick_1khz), .button_in(btn_up),
        .debounced_level(up_lvl), .pulse_out(up_pulse)
    );

    debounce_sync #(.DEBOUNCE_LIMIT(20)) db_down (
        .clk(clk), .rst_n(rst_n), .tick_1khz(tick_1khz), .button_in(btn_down),
        .debounced_level(down_lvl), .pulse_out(down_pulse)
    );

    debounce_sync #(.DEBOUNCE_LIMIT(20)) db_alarm_en (
        .clk(clk), .rst_n(rst_n), .tick_1khz(tick_1khz), .button_in(btn_alarm_en),
        .debounced_level(alarm_en_lvl), .pulse_out(alarm_en_pulse)
    );

    debounce_sync #(.DEBOUNCE_LIMIT(20)) db_snooze (
        .clk(clk), .rst_n(rst_n), .tick_1khz(tick_1khz), .button_in(btn_snooze),
        .debounced_level(snooze_lvl), .pulse_out(snooze_pulse)
    );

    // =========================================================================
    // 3. User Interface State Machine (UI FSM)
    // =========================================================================
    wire [2:0] ui_state;
    wire       freeze_time;
    wire       set_alarm_mode;
    wire       show_alarm_time;
    wire       blink_hr;
    wire       blink_min;
    wire       hr_mode_12_24;
    wire       alarm_en;
    wire       disp_sec_mode;
    
    wire       inc_hr_pulse, dec_hr_pulse, inc_min_pulse, dec_min_pulse;
    wire       inc_alarm_hr_pulse, dec_alarm_hr_pulse, inc_alarm_min_pulse, dec_alarm_min_pulse;
    wire       show_stopwatch, sw_start_stop_pulse, sw_reset_pulse;
    wire       ring_en;

    ui_fsm ui_fsm_inst (
        .clk(clk),
        .rst_n(rst_n),
        .mode_pulse(mode_pulse),
        .up_pulse(up_pulse),
        .down_pulse(down_pulse),
        .alarm_en_pulse(alarm_en_pulse),
        .ring_en(ring_en),
        
        .state(ui_state),
        .freeze_time(freeze_time),
        .set_alarm_mode(set_alarm_mode),
        .show_alarm_time(show_alarm_time),
        .blink_hr(blink_hr),
        .blink_min(blink_min),
        .hr_mode_12_24(hr_mode_12_24),
        .alarm_en(alarm_en),
        .disp_sec_mode(disp_sec_mode),
        
        .inc_hr_pulse(inc_hr_pulse),
        .dec_hr_pulse(dec_hr_pulse),
        .inc_min_pulse(inc_min_pulse),
        .dec_min_pulse(dec_min_pulse),
        .inc_alarm_hr_pulse(inc_alarm_hr_pulse),
        .dec_alarm_hr_pulse(dec_alarm_hr_pulse),
        .inc_alarm_min_pulse(inc_alarm_min_pulse),
        .dec_alarm_min_pulse(dec_alarm_min_pulse),
        
        .show_stopwatch(show_stopwatch),
        .sw_start_stop_pulse(sw_start_stop_pulse),
        .sw_reset_pulse(sw_reset_pulse)
    );

    // LED Status feedback
    assign led_alarm = alarm_en;
    assign aud_sd    = 1'b1;         // Enable Nexys A7 onboard audio amplifier

    reg [9:0] blink_cnt;
    reg       blink_1hz;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            blink_cnt <= 0;
            blink_1hz <= 1'b0;
        end else if (tick_1khz) begin
            if (blink_cnt >= 499) begin
                blink_cnt <= 0;
                blink_1hz <= ~blink_1hz;
            end else begin
                blink_cnt <= blink_cnt + 1'b1;
            end
        end
    end

    assign led_snooze = (alarm_fsm_inst.state == 2'b10) && blink_1hz;

    // =========================================================================
    // 4. Real-Time Clock Core Counter
    // =========================================================================
    wire [3:0] curr_hr_tens, curr_hr_ones;
    wire [3:0] curr_min_tens, curr_min_ones;
    wire [3:0] curr_sec_tens, curr_sec_ones;
    
    wire [3:0] out_hr_tens, out_hr_ones;
    wire [3:0] out_min_tens, out_min_ones;
    wire [3:0] out_sec_tens, out_sec_ones;
    wire       pm_flag;

    time_core time_core_inst (
        .clk(clk),
        .rst_n(rst_n),
        .tick_1khz(tick_1khz),
        .inc_hr_pulse(inc_hr_pulse),
        .dec_hr_pulse(dec_hr_pulse),
        .inc_min_pulse(inc_min_pulse),
        .dec_min_pulse(dec_min_pulse),
        .freeze_time(freeze_time),
        .hr_mode_12_24(hr_mode_12_24),
        
        .r_hr_tens(curr_hr_tens),
        .r_hr_ones(curr_hr_ones),
        .r_min_tens(curr_min_tens),
        .r_min_ones(curr_min_ones),
        .r_sec_tens(curr_sec_tens),
        .r_sec_ones(curr_sec_ones),
        
        .out_hr_tens(out_hr_tens),
        .out_hr_ones(out_hr_ones),
        .out_min_tens(out_min_tens),
        .out_min_ones(out_min_ones),
        .out_sec_tens(out_sec_tens),
        .out_sec_ones(out_sec_ones),
        .pm_flag(pm_flag)
    );

    // =========================================================================
    // 5. Alarm FSM & Comparator
    // =========================================================================
    wire [3:0] alarm_hr_tens, alarm_hr_ones;
    wire [3:0] alarm_min_tens, alarm_min_ones;
    
    
    // Stop the alarm when any main navigation or control buttons are pressed
    // (specifically MODE or ALARM EN) while ringing.
    wire stop_alarm;
    assign stop_alarm = mode_pulse || alarm_en_pulse;

    alarm_fsm alarm_fsm_inst (
        .clk(clk),
        .rst_n(rst_n),
        .tick_1khz(tick_1khz),
        
        .curr_hr_tens(curr_hr_tens),
        .curr_hr_ones(curr_hr_ones),
        .curr_min_tens(curr_min_tens),
        .curr_min_ones(curr_min_ones),
        .curr_sec_tens(curr_sec_tens),
        .curr_sec_ones(curr_sec_ones),
        
        .alarm_en(alarm_en),
        .snooze_pulse(snooze_pulse),
        .stop_pulse(stop_alarm),
        
        .inc_alarm_hr_pulse(inc_alarm_hr_pulse),
        .dec_alarm_hr_pulse(dec_alarm_hr_pulse),
        .inc_alarm_min_pulse(inc_alarm_min_pulse),
        .dec_alarm_min_pulse(dec_alarm_min_pulse),
        .set_alarm_mode(set_alarm_mode),
        
        .alarm_hr_tens(alarm_hr_tens),
        .alarm_hr_ones(alarm_hr_ones),
        .alarm_min_tens(alarm_min_tens),
        .alarm_min_ones(alarm_min_ones),
        
        .ring_en(ring_en)
    );

    // =========================================================================
    // 6. Stopwatch
    // =========================================================================
    wire [3:0] sw_cen_tens, sw_cen_ones;
    wire [3:0] sw_sec_tens, sw_sec_ones;
    wire [3:0] sw_min_tens, sw_min_ones;
    
    stopwatch stopwatch_inst (
        .clk(clk),
        .rst_n(rst_n),
        .tick_1khz(tick_1khz),
        .start_stop_pulse(sw_start_stop_pulse),
        .reset_pulse(sw_reset_pulse),
        .sw_cen_tens(sw_cen_tens),
        .sw_cen_ones(sw_cen_ones),
        .sw_sec_tens(sw_sec_tens),
        .sw_sec_ones(sw_sec_ones),
        .sw_min_tens(sw_min_tens),
        .sw_min_ones(sw_min_ones)
    );

    // =========================================================================
    // 7. Sound Tone Modulator (Buzzer)
    // =========================================================================
    buzzer #(
        .CLK_FREQ(CLK_FREQ),
        .TONE_FREQ(2000)
    ) buzzer_inst (
        .clk(clk),
        .rst_n(rst_n),
        .tick_1khz(tick_1khz),
        .ring_en(ring_en),
        .buzzer_out(buzzer_out)
    );

    // =========================================================================
    // 8. Display Multiplexing and Formatting Selector
    // =========================================================================
    // Select whether segment driver displays Alarm register, Stopwatch, or Clock time.
    wire [3:0] active_hr_tens  = show_stopwatch ? sw_sec_tens : (show_alarm_time ? alarm_hr_tens  : out_hr_tens);
    wire [3:0] active_hr_ones  = show_stopwatch ? sw_sec_ones : (show_alarm_time ? alarm_hr_ones  : out_hr_ones);
    wire [3:0] active_min_tens = show_stopwatch ? sw_cen_tens : (show_alarm_time ? alarm_min_tens : out_min_tens);
    wire [3:0] active_min_ones = show_stopwatch ? sw_cen_ones : (show_alarm_time ? alarm_min_ones : out_min_ones);
    wire [3:0] active_sec_tens = (show_alarm_time || show_stopwatch) ? 4'd0 : out_sec_tens;
    wire [3:0] active_sec_ones = (show_alarm_time || show_stopwatch) ? 4'd0 : out_sec_ones;

    wire [3:0] an_lower;
    assign an[3:0] = an_lower;
    assign an[7:4] = 4'b1111; // Disable upper 4 digits on Nexys A7 8-digit displays

    seg_mux seg_mux_inst (
        .clk(clk),
        .rst_n(rst_n),
        .tick_1khz(tick_1khz),
        
        .curr_hr_tens(curr_hr_tens),
        .curr_hr_ones(curr_hr_ones),

        .hr_tens(active_hr_tens),
        .hr_ones(active_hr_ones),
        .min_tens(active_min_tens),
        .min_ones(active_min_ones),
        .sec_tens(active_sec_tens),
        .sec_ones(active_sec_ones),
        
        .disp_mode((disp_sec_mode && !show_alarm_time && !show_stopwatch)), // Mux display format (HH:MM or MM:SS)
        .blink_hr(blink_hr),
        .blink_min(blink_min),
        .pm_flag(pm_flag && !show_alarm_time && !show_stopwatch),
        .alarm_en(alarm_en),
        
        .seg(seg),
        .an(an_lower),
        .dp(dp),
        .colon(colon)
    );

endmodule
