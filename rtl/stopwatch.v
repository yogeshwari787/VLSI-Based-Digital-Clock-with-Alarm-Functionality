// =============================================================================
// Module Name: stopwatch
// Description: Stopwatch core counting Centiseconds, Seconds, and Minutes.
//              Controlled via start/stop and reset pulses.
// =============================================================================

`timescale 1ns / 1ps

module stopwatch (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       tick_1khz,          // 1 kHz enable pulse
    
    input  wire       start_stop_pulse,   // Toggles run state
    input  wire       reset_pulse,        // Resets counters to zero when stopped
    
    output reg  [3:0] sw_cen_tens,        // Centiseconds tens (0-9)
    output reg  [3:0] sw_cen_ones,        // Centiseconds ones (0-9)
    output reg  [3:0] sw_sec_tens,        // Seconds tens (0-5)
    output reg  [3:0] sw_sec_ones,        // Seconds ones (0-9)
    output reg  [3:0] sw_min_tens,        // Minutes tens (0-5)
    output reg  [3:0] sw_min_ones         // Minutes ones (0-9)
);

    reg running;
    
    // Toggle running state
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            running <= 1'b0;
        end else if (start_stop_pulse) begin
            running <= ~running;
        end else if (reset_pulse) begin
            running <= 1'b0; // Stop when reset is pressed
        end
    end

    // Clock divider: 1 kHz to 100 Hz (Centiseconds)
    reg [3:0] ms_cnt;
    wire tick_100hz = (ms_cnt == 4'd9) && tick_1khz && running;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ms_cnt <= 4'd0;
        end else if (reset_pulse) begin
            ms_cnt <= 4'd0;
        end else if (tick_1khz && running) begin
            if (ms_cnt == 4'd9) begin
                ms_cnt <= 4'd0;
            end else begin
                ms_cnt <= ms_cnt + 1'b1;
            end
        end
    end

    // Stopwatch Counters
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sw_cen_ones <= 4'd0;
            sw_cen_tens <= 4'd0;
            sw_sec_ones <= 4'd0;
            sw_sec_tens <= 4'd0;
            sw_min_ones <= 4'd0;
            sw_min_tens <= 4'd0;
        end else if (reset_pulse) begin
            sw_cen_ones <= 4'd0;
            sw_cen_tens <= 4'd0;
            sw_sec_ones <= 4'd0;
            sw_sec_tens <= 4'd0;
            sw_min_ones <= 4'd0;
            sw_min_tens <= 4'd0;
        end else if (tick_100hz) begin
            if (sw_cen_ones == 4'd9) begin
                sw_cen_ones <= 4'd0;
                if (sw_cen_tens == 4'd9) begin
                    sw_cen_tens <= 4'd0;
                    if (sw_sec_ones == 4'd9) begin
                        sw_sec_ones <= 4'd0;
                        if (sw_sec_tens == 4'd5) begin
                            sw_sec_tens <= 4'd0;
                            if (sw_min_ones == 4'd9) begin
                                sw_min_ones <= 4'd0;
                                if (sw_min_tens == 4'd5) begin
                                    sw_min_tens <= 4'd0;
                                end else begin
                                    sw_min_tens <= sw_min_tens + 1'b1;
                                end
                            end else begin
                                sw_min_ones <= sw_min_ones + 1'b1;
                            end
                        end else begin
                            sw_sec_tens <= sw_sec_tens + 1'b1;
                        end
                    end else begin
                        sw_sec_ones <= sw_sec_ones + 1'b1;
                    end
                end else begin
                    sw_cen_tens <= sw_cen_tens + 1'b1;
                end
            end else begin
                sw_cen_ones <= sw_cen_ones + 1'b1;
            end
        end
    end

endmodule
