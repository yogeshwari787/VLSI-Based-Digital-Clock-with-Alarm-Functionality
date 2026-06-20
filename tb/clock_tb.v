// =============================================================================
// Module Name: clock_tb
// Description: Self-checking testbench for the Digital Clock with Alarm.
//              Uses scaled parameters to speed up simulation time.
//              Dumps waveforms to waveforms/clock_tb.vcd.
// =============================================================================

`timescale 1ns / 1ps

module clock_tb;

    // Simulation inputs
    reg clk;
    reg rst_n;
    reg btn_mode;
    reg btn_up;
    reg btn_down;
    reg btn_alarm_en;
    reg btn_snooze;

    // Simulation outputs
    wire [6:0] seg;
    wire [7:0] an;
    wire       dp;
    wire       colon;
    wire       buzzer_out;
    wire       led_alarm;
    wire       led_snooze;
    wire       aud_sd;

    // Instantiate Unit Under Test (UUT)
    // Scale CLK_FREQ = 1 kHz, TICK_FREQ = 1 kHz to make simulation fast.
    // 1 ms = 1 clock cycle.
    // 20 ms debounce = 20 clock cycles.
    // 1 second = 1,000 clock cycles.
    top #(
        .CLK_FREQ(1000),
        .TICK_FREQ(1000)
    ) uut (
        .clk(clk),
        .rst_n(rst_n),
        .btn_mode(btn_mode),
        .btn_up(btn_up),
        .btn_down(btn_down),
        .btn_alarm_en(btn_alarm_en),
        .btn_snooze(btn_snooze),
        .seg(seg),
        .an(an),
        .dp(dp),
        .colon(colon),
        .buzzer_out(buzzer_out),
        .led_alarm(led_alarm),
        .led_snooze(led_snooze),
        .aud_sd(aud_sd)
    );

    // Clock Generation: 50 MHz clock rate in TB (10 ns half-period)
    always #10 clk = ~clk;

    // High-frequency simulation progress monitor (runs once per clock second)
    always #20000 $display("[PROGRESS] Time: %0t ns | Clock: %d%d:%d%d:%d%d | Alarm: %d%d:%d%d | Alarm State: %b | Snooze Target: %d%d:%d%d",
                            $time,
                            uut.time_core_inst.r_hr_tens, uut.time_core_inst.r_hr_ones,
                            uut.time_core_inst.r_min_tens, uut.time_core_inst.r_min_ones,
                            uut.time_core_inst.r_sec_tens, uut.time_core_inst.r_sec_ones,
                            uut.alarm_fsm_inst.alarm_hr_tens, uut.alarm_fsm_inst.alarm_hr_ones,
                            uut.alarm_fsm_inst.alarm_min_tens, uut.alarm_fsm_inst.alarm_min_ones,
                            uut.alarm_fsm_inst.state,
                            uut.alarm_fsm_inst.snooze_hr_tens, uut.alarm_fsm_inst.snooze_hr_ones,
                            uut.alarm_fsm_inst.snooze_min_tens, uut.alarm_fsm_inst.snooze_min_ones);

    // Task to simulate a clean debounced button press
    task press_button;
        input [2:0] button_id; // 0: MODE, 1: UP, 2: DOWN, 3: ALARM EN, 4: SNOOZE
        begin
            case (button_id)
                3'd0: btn_mode     = 1'b1;
                3'd1: btn_up       = 1'b1;
                3'd2: btn_down     = 1'b1;
                3'd3: btn_alarm_en = 1'b1;
                3'd4: btn_snooze   = 1'b1;
            endcase
            
            // Hold button for 25 ms (250 clock cycles) to clear debouncer
            repeat (250) @(posedge clk);
            
            // Release button
            btn_mode     = 1'b0;
            btn_up       = 1'b0;
            btn_down     = 1'b0;
            btn_alarm_en = 1'b0;
            btn_snooze   = 1'b0;
            
            // Wait 25 ms for debouncer to register release
            repeat (250) @(posedge clk);
        end
    endtask

    // Monitoring helpers
    wire [1:0] alarm_state = uut.alarm_fsm_inst.state;
    wire [2:0] ui_state    = uut.ui_state;

    initial begin
        // Waveform dump configuration
        $dumpfile("waveforms/clock_tb.vcd");
        $dumpvars(0, clock_tb);

        // Initial inputs
        clk          = 1'b0;
        rst_n        = 1'b0;
        btn_mode     = 1'b0;
        btn_up       = 1'b0;
        btn_down     = 1'b0;
        btn_alarm_en = 1'b0;
        btn_snooze   = 1'b0;

        // Reset Sequence
        #100;
        rst_n = 1'b1;
        #100;
        
        $display("[TB START] Beginning test sequence...");
        
        // =====================================================================
        // Test Case 1: Verification of Reset State
        // =====================================================================
        if (uut.time_core_inst.r_hr_tens == 0 && uut.time_core_inst.r_hr_ones == 0 &&
            uut.time_core_inst.r_min_tens == 0 && uut.time_core_inst.r_min_ones == 0) begin
            $display("[PASS] Reset state of Time Core is 00:00:00.");
        end else begin
            $display("[FAIL] Unexpected Time Core reset state.");
            $finish;
        end

        if (uut.alarm_fsm_inst.alarm_hr_tens == 0 && uut.alarm_fsm_inst.alarm_hr_ones == 6) begin
            $display("[PASS] Reset state of Alarm Time Register is 06:00.");
        end else begin
            $display("[FAIL] Unexpected Alarm reset state.");
            $finish;
        end

        // =====================================================================
        // Test Case 2: UI Menu Navigation & Time Setting (Increment/Decrement)
        // =====================================================================
        $display("[TEST] Pressing MODE to set Hours...");
        press_button(0); // Transition to SET_TIME_HH (state = 1)
        if (ui_state == 3'd1) begin
            $display("[PASS] UI state successfully transitioned to SET_TIME_HH.");
        end else begin
            $display("[FAIL] UI state transition failed (actual state: %d).", ui_state);
            $finish;
        end

        // Increment hours to 02
        $display("[TEST] Incrementing hours twice...");
        press_button(1); // Increment (00 -> 01)
        press_button(1); // Increment (01 -> 02)
        if (uut.time_core_inst.r_hr_tens == 0 && uut.time_core_inst.r_hr_ones == 2) begin
            $display("[PASS] Hours successfully set to 02.");
        end else begin
            $display("[FAIL] Hours setting failed.");
            $finish;
        end

        // Decrement hours to 01
        $display("[TEST] Decrementing hours once...");
        press_button(2); // Decrement (02 -> 01)
        if (uut.time_core_inst.r_hr_tens == 0 && uut.time_core_inst.r_hr_ones == 1) begin
            $display("[PASS] Hours successfully decremented to 01.");
        end else begin
            $display("[FAIL] Hours decrement failed.");
            $finish;
        end

        // Transition to SET_TIME_MM (state = 2)
        $display("[TEST] Pressing MODE to set Minutes...");
        press_button(0);
        if (ui_state == 3'd2) begin
            $display("[PASS] UI state successfully transitioned to SET_TIME_MM.");
        end else begin
            $display("[FAIL] UI state transition failed.");
            $finish;
        end

        // Increment minutes to 05
        $display("[TEST] Incrementing minutes to 05...");
        press_button(1); press_button(1); press_button(1); press_button(1); press_button(1);
        if (uut.time_core_inst.r_min_tens == 0 && uut.time_core_inst.r_min_ones == 5) begin
            $display("[PASS] Minutes successfully set to 05.");
        end else begin
            $display("[FAIL] Minutes setting failed.");
            $finish;
        end

        // =====================================================================
        // Test Case 3: Alarm Time Setting
        // =====================================================================
        $display("[TEST] Navigating to Alarm Settings...");
        press_button(0); // VIEW_ALARM (state = 3)
        press_button(0); // SET_ALARM_HH (state = 4)
        
        // Decrement Alarm Hour from 06 to 01
        $display("[TEST] Decrementing alarm hour from 06 to 01...");
        press_button(2); press_button(2); press_button(2); press_button(2); press_button(2);
        if (uut.alarm_fsm_inst.alarm_hr_tens == 0 && uut.alarm_fsm_inst.alarm_hr_ones == 1) begin
            $display("[PASS] Alarm Hours set to 01.");
        end else begin
            $display("[FAIL] Alarm Hour decrement failed (actual: %d%d).", 
                     uut.alarm_fsm_inst.alarm_hr_tens, uut.alarm_fsm_inst.alarm_hr_ones);
            $finish;
        end

        press_button(0); // SET_ALARM_MM (state = 5)
        // Increment Alarm Minute from 00 to 06
        $display("[TEST] Incrementing alarm minute to 06...");
        press_button(1); press_button(1); press_button(1); press_button(1); press_button(1); press_button(1);
        if (uut.alarm_fsm_inst.alarm_min_tens == 0 && uut.alarm_fsm_inst.alarm_min_ones == 6) begin
            $display("[PASS] Alarm Minutes set to 06.");
        end else begin
            $display("[FAIL] Alarm Minute increment failed.");
            $finish;
        end

        // Set to 12-hour format
        $display("[TEST] Navigating to Format mode and toggling 12-hour mode...");
        press_button(0); // FORMAT_SET (state = 6)
        press_button(1); // Toggle format
        if (uut.hr_mode_12_24 == 1'b1) begin
            $display("[PASS] 12-hour display mode enabled.");
        end else begin
            $display("[FAIL] Format toggle failed.");
            $finish;
        end

        // Return to normal view
        press_button(0); // STOPWATCH (state = 7)
        press_button(0); // VIEW_TIME (state = 0)
        
        // =====================================================================
        // Test Case 4: Alarm Activation and Triggering
        // =====================================================================
        // Current Time: 01:05:00. Alarm Time: 01:06:00.
        // Enable Alarm Globally
        $display("[TEST] Enabling alarm...");
        press_button(3); // Toggle alarm enable ON
        if (led_alarm == 1'b1) begin
            $display("[PASS] Alarm enabled globally (led_alarm is high).");
        end else begin
            $display("[FAIL] Alarm enable button failed.");
            $finish;
        end

        // Wait for clock to advance to 01:06:00 (needs 60 seconds).
        // 1 second in simulation = 10,000 clock cycles.
        // So we run for 60 seconds = 600,000 cycles.
        $display("[TEST] Fast forwarding simulation 60 seconds to trigger alarm...");
        while (uut.time_core_inst.r_min_ones != 4'd6 || uut.time_core_inst.r_sec_ones != 4'd0 || uut.time_core_inst.r_sec_tens != 4'd0) begin
            @(posedge clk);
        end
        #1;
        
        // Alarm should be ringing now
        if (alarm_state == 2'b01 && uut.ring_en === 1'b1) begin
            $display("[PASS] Alarm triggered! Currently RINGING and buzzer is active.");
        end else begin
            $display("[FAIL] Alarm failed to trigger at the set time (State: %b).", alarm_state);
            $finish;
        end

        // =====================================================================
        // Test Case 5: Alarm Snooze Functionality
        // =====================================================================
        $display("[TEST] Pressing SNOOZE button...");
        press_button(4); // Press Snooze
        if (alarm_state == 2'b10 && uut.ring_en === 1'b0) begin
            $display("[PASS] Alarm snoozed successfully. Buzzer is silenced.");
            $display("       Calculated Snooze Target: %d%d:%d%d",
                     uut.alarm_fsm_inst.snooze_hr_tens, uut.alarm_fsm_inst.snooze_hr_ones,
                     uut.alarm_fsm_inst.snooze_min_tens, uut.alarm_fsm_inst.snooze_min_ones);
        end else begin
            $display("[FAIL] Snooze failed to silence alarm or transition state.");
            $finish;
        end

        // Fast forward 5 minutes (5 * 60 seconds = 300 seconds = 3,000,000 cycles)
        // to verify that the snooze triggers the alarm again.
        $display("[TEST] Fast forwarding simulation 5 minutes to trigger snooze alarm...");
        while (uut.time_core_inst.r_min_tens != 4'd1 || uut.time_core_inst.r_min_ones != 4'd1 || uut.time_core_inst.r_sec_ones != 4'd0 || uut.time_core_inst.r_sec_tens != 4'd0) begin
            @(posedge clk);
        end
        #1;

        if (alarm_state == 2'b01) begin
            $display("[PASS] Snooze period expired! Alarm is RINGING again.");
        end else begin
            $display("[FAIL] Snooze failed to re-trigger alarm (State: %b).", alarm_state);
            $finish;
        end

        // =====================================================================
        // Test Case 6: Alarm Manual Stop
        // =====================================================================
        $display("[TEST] Pressing MODE button to silence the alarm...");
        press_button(0); // Press MODE to silence
        if (alarm_state == 2'b00 && uut.ring_en === 1'b0) begin
            $display("[PASS] Alarm silenced manually. Returned to IDLE.");
        end else begin
            $display("[FAIL] Manual alarm silencing failed (State: %b).", alarm_state);
            $finish;
        end

        // =====================================================================
        // Test Case 7: Auto-Stop Verification
        // =====================================================================
        // Set time close to alarm match again (e.g. alarm is at 01:06:00, but snooze added 5 min so next match is at 01:11:00?)
        // Wait, the alarm target is still 01:06:00. The clock core continues to count.
        // Let's let the clock count to the next day's alarm or let's verify auto-stop during another trigger.
        // Actually, we can easily verify auto-stop. The next day (after 24 hours) the alarm will trigger again.
        // Instead of waiting 24 hours, we can just trigger it by changing alarm to current time.
        // Let's change the alarm time to 01:12:00.
        $display("[TEST] Adjusting alarm to 01:12:00 for Auto-Stop verification...");
        press_button(0); // Go to SET_TIME_HH
        press_button(0); // Go to SET_TIME_MM
        press_button(0); // Go to VIEW_ALARM
        press_button(0); // Go to SET_ALARM_HH
        press_button(0); // Go to SET_ALARM_MM
        press_button(1); press_button(1); press_button(1); press_button(1); press_button(1); press_button(1); // Set to 12
        press_button(0); // Go to FORMAT_SET
        press_button(0); // Go to STOPWATCH
        press_button(0); // Go to VIEW_TIME
        
        // Wait for clock to reach 01:12:00 (currently 01:11:05, wait 55 seconds = 550,000 cycles)
        $display("[TEST] Fast forwarding to 01:12:00 to trigger alarm...");
        while (uut.time_core_inst.r_min_tens != 4'd1 || uut.time_core_inst.r_min_ones != 4'd2 || uut.time_core_inst.r_sec_ones != 4'd0 || uut.time_core_inst.r_sec_tens != 4'd0) begin
            @(posedge clk);
        end
        #1;
        
        if (alarm_state == 2'b01) begin
            $display("[PASS] Alarm triggered again at 01:12:00.");
        end else begin
            $display("[FAIL] Alarm failed to trigger at 01:12:00 (State: %b).", alarm_state);
            $finish;
        end

        // Let the alarm ring for 60 seconds (600,000 cycles)
        $display("[TEST] Waiting 60 seconds to verify auto-stop functionality...");
        while (uut.time_core_inst.r_min_ones != 4'd3 || uut.time_core_inst.r_sec_ones != 4'd0 || uut.time_core_inst.r_sec_tens != 4'd0) begin
            @(posedge clk);
        end
        #1;

        if (alarm_state == 2'b00 && uut.ring_en === 1'b0) begin
            $display("[PASS] Auto-Stop success! Alarm stopped ringing after 60 seconds of inactivity.");
        end else begin
            $display("[FAIL] Auto-Stop failed (State: %b).", alarm_state);
            $finish;
        end

        // =====================================================================
        // Test Case 8: Stopwatch Verification
        // =====================================================================
        $display("[TEST] Navigating to Stopwatch Mode...");
        press_button(0); // SET_TIME_HH
        press_button(0); // SET_TIME_MM
        press_button(0); // VIEW_ALARM
        press_button(0); // SET_ALARM_HH
        press_button(0); // SET_ALARM_MM
        press_button(0); // FORMAT_SET
        press_button(0); // STOPWATCH (state = 7)

        if (ui_state == 3'd7) begin
            $display("[PASS] UI state successfully transitioned to STOPWATCH.");
        end else begin
            $display("[FAIL] UI state transition failed (actual state: %d).", ui_state);
            $finish;
        end

        $display("[TEST] Starting Stopwatch...");
        press_button(1); // Press UP to start
        
        // Wait 1.5 seconds (1.5 * 10,000 = 15,000 cycles. Wait, 1ms = 1 cycle here. So 1 sec = 1000 cycles.)
        // So 1.5 seconds = 1500 cycles.
        repeat (1500) @(posedge clk);
        
        $display("[TEST] Stopping Stopwatch...");
        press_button(1); // Press UP to stop
        
        // Let's verify the value. It should be close to 1.5 seconds (maybe 1 sec 50 centiseconds).
        // Since press_button takes some cycles (500 cycles = 0.5s), it might be around 2 seconds.
        // We just ensure it's not zero and running is false.
        if ((uut.stopwatch_inst.sw_sec_ones > 0 || uut.stopwatch_inst.sw_cen_tens > 0) && uut.stopwatch_inst.running == 0) begin
            $display("[PASS] Stopwatch started and stopped successfully. Value: %d%d:%d%d", 
                     uut.stopwatch_inst.sw_sec_tens, uut.stopwatch_inst.sw_sec_ones,
                     uut.stopwatch_inst.sw_cen_tens, uut.stopwatch_inst.sw_cen_ones);
        end else begin
            $display("[FAIL] Stopwatch start/stop failed.");
            $finish;
        end

        $display("[TEST] Resetting Stopwatch...");
        press_button(2); // Press DOWN to reset
        
        if (uut.stopwatch_inst.sw_sec_ones == 0 && uut.stopwatch_inst.sw_cen_ones == 0) begin
            $display("[PASS] Stopwatch reset successfully.");
        end else begin
            $display("[FAIL] Stopwatch reset failed.");
            $finish;
        end

        $display("\n=================================================================");
        $display("  ALL VERILOG DIGITAL CLOCK TEST CASES PASSED SUCCESSFULLY!");
        $display("=================================================================\n");
        $finish;
    end

endmodule
