// =============================================================================
// Module Name: clk_en
// Description: Parameterized synchronous clock enable tick generator.
//              Generates a single-cycle pulse (tick) at the target frequency
//              without gating the clock, ensuring a single clock domain.
// =============================================================================

`timescale 1ns / 1ps

module clk_en #(
    parameter INPUT_FREQ = 50000000, // Default: 50 MHz system clock
    parameter TICK_FREQ  = 1000      // Default: 1 kHz target frequency
)(
    input  wire clk,                 // System clock input
    input  wire rst_n,               // Active-low asynchronous reset
    output reg  tick                 // Single-cycle enable tick output
);

    // Calculate maximum counter value
    localparam MAX_COUNT = (INPUT_FREQ / TICK_FREQ) - 1;
    
    // Determine required bit width for counter
    localparam WIDTH = $clog2(INPUT_FREQ / TICK_FREQ);

    reg [WIDTH-1:0] count;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= 0;
            tick  <= 1'b0;
        end else begin
            if (count >= MAX_COUNT) begin
                count <= 0;
                tick  <= 1'b1;
            end else begin
                count <= count + 1'b1;
                tick  <= 1'b0;
            end
        end
    end

endmodule
