// =============================================================================
// Module Name: time_core
// Description: BCD clock counter (HH:MM:SS) in a single clock domain.
//              Derives a 1 Hz tick from the 1 kHz tick. Supports time setting,
//              and dynamically converts internal 24-hour time to 12-hour mode
//              output based on the hr_mode_12_24 configuration signal.
// =============================================================================

`timescale 1ns / 1ps

module time_core (
    input  wire clk,                 // System clock
    input  wire rst_n,               // Active-low asynchronous reset
    input  wire tick_1khz,           // 1 kHz clock enable tick
    input  wire inc_hr_pulse,        // Pulse to manually increment hour
    input  wire dec_hr_pulse,        // Pulse to manually decrement hour
    input  wire inc_min_pulse,       // Pulse to manually increment minute
    input  wire dec_min_pulse,       // Pulse to manually decrement minute
    input  wire freeze_time,         // Freeze counting for time setting
    input  wire hr_mode_12_24,       // 0 = 24-hour format, 1 = 12-hour format
    
    // Internal 24h BCD registers (used for alarm comparison)
    output reg  [3:0] r_hr_tens,
    output reg  [3:0] r_hr_ones,
    output reg  [3:0] r_min_tens,
    output reg  [3:0] r_min_ones,
    output reg  [3:0] r_sec_tens,
    output reg  [3:0] r_sec_ones,

    // Dynamic Display outputs
    output reg  [3:0] out_hr_tens,
    output reg  [3:0] out_hr_ones,
    output reg  [3:0] out_min_tens,
    output reg  [3:0] out_min_ones,
    output reg  [3:0] out_sec_tens,
    output reg  [3:0] out_sec_ones,
    output reg        pm_flag        // High when time is PM (in 12h mode)
);

    // 1 Hz generator: divides 1 kHz tick by 1000
    reg [9:0] ticks_1hz;
    reg       tick_1hz;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ticks_1hz <= 0;
            tick_1hz   <= 1'b0;
        end else if (tick_1khz) begin
            if (ticks_1hz >= 999) begin
                ticks_1hz <= 0;
                tick_1hz   <= 1'b1;
            end else begin
                ticks_1hz <= ticks_1hz + 1'b1;
                tick_1hz   <= 1'b0;
            end
        end else begin
            tick_1hz <= 1'b0;
        end
    end

    // Real-Time Counter Logic (24-hour BCD core)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            r_sec_ones <= 4'd0;
            r_sec_tens <= 4'd0;
            r_min_ones <= 4'd0;
            r_min_tens <= 4'd0;
            r_hr_ones  <= 4'd0;
            r_hr_tens  <= 4'd0;
        end else begin
            if (freeze_time) begin
                // Reset seconds in set mode to allow precise clock synchronization
                r_sec_ones <= 4'd0;
                r_sec_tens <= 4'd0;
                
                // Manual Minute Increment/Decrement
                if (inc_min_pulse) begin
                    if (r_min_ones == 4'd9) begin
                        r_min_ones <= 4'd0;
                        if (r_min_tens == 4'd5) begin
                            r_min_tens <= 4'd0;
                        end else begin
                            r_min_tens <= r_min_tens + 1'b1;
                        end
                    end else begin
                        r_min_ones <= r_min_ones + 1'b1;
                    end
                end else if (dec_min_pulse) begin
                    if (r_min_ones == 4'd0) begin
                        r_min_ones <= 4'd9;
                        if (r_min_tens == 4'd0) begin
                            r_min_tens <= 4'd5;
                        end else begin
                            r_min_tens <= r_min_tens - 1'b1;
                        end
                    end else begin
                        r_min_ones <= r_min_ones - 1'b1;
                    end
                end

                // Manual Hour Increment/Decrement
                if (inc_hr_pulse) begin
                    if (r_hr_tens == 4'd2 && r_hr_ones == 4'd3) begin
                        r_hr_tens <= 4'd0;
                        r_hr_ones <= 4'd0;
                    end else if (r_hr_ones == 4'd9) begin
                        r_hr_ones <= 4'd0;
                        r_hr_tens <= r_hr_tens + 1'b1;
                    end else begin
                        r_hr_ones <= r_hr_ones + 1'b1;
                    end
                end else if (dec_hr_pulse) begin
                    if (r_hr_tens == 4'd0 && r_hr_ones == 4'd0) begin
                        r_hr_tens <= 4'd2;
                        r_hr_ones <= 4'd3;
                    end else if (r_hr_ones == 4'd0) begin
                        r_hr_ones <= 4'd9;
                        r_hr_tens <= r_hr_tens - 1'b1;
                    end else begin
                        r_hr_ones <= r_hr_ones - 1'b1;
                    end
                end
            end else if (tick_1hz) begin
                // Normal clock ticking
                if (r_sec_ones == 4'd9) begin
                    r_sec_ones <= 4'd0;
                    if (r_sec_tens == 4'd5) begin
                        r_sec_tens <= 4'd0;
                        // Increment Minutes
                        if (r_min_ones == 4'd9) begin
                            r_min_ones <= 4'd0;
                            if (r_min_tens == 4'd5) begin
                                r_min_tens <= 4'd0;
                                // Increment Hours
                                if (r_hr_tens == 4'd2 && r_hr_ones == 4'd3) begin
                                    r_hr_tens <= 4'd0;
                                    r_hr_ones <= 4'd0;
                                end else if (r_hr_ones == 4'd9) begin
                                    r_hr_ones <= 4'd0;
                                    r_hr_tens <= r_hr_tens + 1'b1;
                                end else begin
                                    r_hr_ones <= r_hr_ones + 1'b1;
                                end
                            end else begin
                                r_min_tens <= r_min_tens + 1'b1;
                            end
                        end else begin
                            r_min_ones <= r_min_ones + 1'b1;
                        end
                    end else begin
                        r_sec_tens <= r_sec_tens + 1'b1;
                    end
                end else begin
                    r_sec_ones <= r_sec_ones + 1'b1;
                end
            end
        end
    end

    // Dynamic Time Format Converter logic (24h Core to Display outputs)
    reg [5:0] bin_hr;
    reg [5:0] display_hr;

    always @(*) begin
        bin_hr = (r_hr_tens * 10) + r_hr_ones;
        
        // Pass-through seconds and minutes
        out_sec_ones = r_sec_ones;
        out_sec_tens = r_sec_tens;
        out_min_ones = r_min_ones;
        out_min_tens = r_min_tens;

        if (hr_mode_12_24) begin
            // 12-hour conversion
            if (bin_hr == 6'd0) begin
                display_hr = 6'd12;
                pm_flag    = 1'b0; // 12 AM
            end else if (bin_hr == 6'd12) begin
                display_hr = 6'd12;
                pm_flag    = 1'b1; // 12 PM
            end else if (bin_hr > 6'd12) begin
                display_hr = bin_hr - 12;
                pm_flag    = 1'b1; // PM
            end else begin
                display_hr = bin_hr;
                pm_flag    = 1'b0; // AM
            end
            
            // Format to BCD display output
            out_hr_tens = display_hr / 10;
            out_hr_ones = display_hr % 10;
        end else begin
            // 24-hour mode output (direct pass-through)
            out_hr_tens = r_hr_tens;
            out_hr_ones = r_hr_ones;
            pm_flag     = 1'b0;
        end
    end

endmodule
