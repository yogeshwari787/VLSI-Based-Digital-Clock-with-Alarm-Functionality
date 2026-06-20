// =============================================================================
// Module Name: buzzer
// Description: Generates a modulated beep signal for the alarm.
//              Divides the 50 MHz clock to create a 2 kHz sound tone.
//              Uses the 1 kHz tick to pulse the beep pattern (250ms on / 250ms off).
// =============================================================================

`timescale 1ns / 1ps

module buzzer #(
    parameter CLK_FREQ = 50000000,   // System clock frequency (50 MHz)
    parameter TONE_FREQ = 2000       // Buzzer tone frequency (2 kHz)
)(
    input  wire clk,                 // System clock
    input  wire rst_n,               // Active-low reset
    input  wire tick_1khz,           // 1 kHz tick
    input  wire ring_en,             // Active-high alarm ring enable
    output wire buzzer_out           // Modulated PWM output for the buzzer
);

    // 2 kHz Audio Tone Generator
    // Count limit for half period: CLK_FREQ / (TONE_FREQ * 2) - 1
    localparam TONE_HALF_PERIOD = (CLK_FREQ / (TONE_FREQ * 2)) - 1;
    reg [$clog2(TONE_HALF_PERIOD + 1)-1:0] tone_cnt;
    reg tone_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tone_cnt <= 0;
            tone_reg <= 1'b0;
        end else begin
            if (tone_cnt >= TONE_HALF_PERIOD) begin
                tone_cnt <= 0;
                tone_reg <= ~tone_reg;
            end else begin
                tone_cnt <= tone_cnt + 1'b1;
            end
        end
    end

    // Beep Pattern Modulator (2 Hz rate: 250 ms ON, 250 ms OFF)
    reg [7:0] pattern_cnt;
    reg       pattern_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pattern_cnt <= 0;
            pattern_reg <= 1'b0;
        end else if (tick_1khz) begin
            if (pattern_cnt >= 249) begin
                pattern_cnt <= 0;
                pattern_reg <= ~pattern_reg;
            end else begin
                pattern_cnt <= pattern_cnt + 1'b1;
            end
        end
    end

    // Combinational output: Tone + Beep Modulation + Ring Enable
    assign buzzer_out = ring_en && pattern_reg && tone_reg;

endmodule
