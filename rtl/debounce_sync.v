// =============================================================================
// Module Name: debounce_sync
// Description: Two-FF synchronizer followed by an integration debouncer.
//              Outputs a stable level and a single clock-cycle pulse.
//              Uses a 1 kHz enable tick for the debounce timing.
// =============================================================================

`timescale 1ns / 1ps

module debounce_sync #(
    parameter DEBOUNCE_LIMIT = 20   // Debounce period in ms (using 1 kHz tick)
)(
    input  wire clk,                 // System clock
    input  wire rst_n,               // Active-low reset
    input  wire tick_1khz,           // 1 kHz clock enable tick
    input  wire button_in,           // Raw noisy button input
    output reg  debounced_level,     // Debounced stable level output
    output reg  pulse_out            // Single clock-cycle pulse on rising edge
);

    // 2-stage Flip-Flop Synchronizer for metastability avoidance
    reg ff1, ff2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ff1 <= 1'b0;
            ff2 <= 1'b0;
        end else begin
            ff1 <= button_in;
            ff2 <= ff1;
        end
    end

    // Integration Debouncer Counter
    reg [$clog2(DEBOUNCE_LIMIT+1)-1:0] count;
    reg prev_debounced_level;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count                <= 0;
            debounced_level      <= 1'b0;
            prev_debounced_level <= 1'b0;
            pulse_out            <= 1'b0;
        end else begin
            // Detect edge change after synchronization
            if (ff2 != debounced_level) begin
                if (tick_1khz) begin
                    if (count >= DEBOUNCE_LIMIT) begin
                        debounced_level <= ff2;
                        count <= 0;
                    end else begin
                        count <= count + 1'b1;
                    end
                end
            end else begin
                count <= 0;
            end

            // Rising edge detection for single cycle pulse output
            prev_debounced_level <= debounced_level;
            pulse_out            <= debounced_level && !prev_debounced_level;
        end
    end

endmodule
