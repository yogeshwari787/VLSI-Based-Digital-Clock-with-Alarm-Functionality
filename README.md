# VLSI-Based Digital Clock with Alarm Functionality

[![Language: Verilog](https://img.shields.io/badge/Language-Verilog_2001-blue.svg)](https://en.wikipedia.org/wiki/Verilog)
[![Simulation: Icarus Verilog](https://img.shields.io/badge/Simulation-Icarus_Verilog-green.svg)](http://iverilog.icarus.com/)
[![Synthesis: Yosys](https://img.shields.io/badge/Synthesis-Yosys-orange.svg)](https://yosyshq.net/yosys/)
[![FPGA Target: Artix--7](https://img.shields.io/badge/FPGA-Xilinx_Artix--7_Nexys--A7-red.svg)](https://digilent.com/reference/programmable-logic/nexys-a7/reference-manual)

An industry-oriented, fully synthesizable Verilog implementation of a **Digital Clock with Alarm, Snooze, 12/24-hour display format switching, and a Scan-Multiplexed 7-Segment Display Controller**. Designed and verified for deployment on the Digilent Nexys A7 FPGA board, as well as local open-source simulation environments.

---

## 1. Project Overview & Data Flow

This project implements a complete digital alarm clock. In digital system design, avoiding gated clocks is critical. The design utilizes a **single global clock domain (50 MHz / 100 MHz)** and generates periodic, single-cycle synchronous clock enable signals (ticks) to drive low-frequency operations (1 kHz multiplexing and 1 Hz ticking) synchronously.

### Simple Explanation
Imagine a master clock ticking extremely fast (50 million times a second). Instead of creating slower clocks by cutting wires or gate circuits (which causes clocks to arrive at different times and corrupts data), we keep the master clock for every component. We build a helper circuit that raises a "go" flag for exactly one tick of the master clock every millisecond and every second. The seconds, minutes, and hours counters only advance when they see this flag. A separate circuit constantly checks if the current time matches the alarm time you set, beep-beeping if they match, and snoozing for 5 minutes if you press the snooze button.

### Technical Data Flow
1. **Clock Input (50 MHz)**: Feeds all flip-flops in the system synchronously.
2. **Clock Divider (`clk_en`)**: Synchronously counts clock periods to assert a single-cycle pulse (`tick_1khz`) every 1 ms.
3. **Synchronizer & Debouncer (`debounce_sync`)**: Push-buttons are synchronized to the clock using a 2-stage Flip-Flop (avoiding metastability) and integrated over a 20 ms window to eliminate noise.
4. **UI State Machine (`ui_fsm`)**: Coordinates button presses (MODE, UP, DOWN, ALARM EN) and maps them to states: VIEW TIME, SET TIME (HH/MM), VIEW ALARM, SET ALARM (HH/MM), and FORMAT SET.
5. **Real-Time Clock Core (`time_core`)**:
   - Derives a 1 Hz pulse from the 1 kHz tick.
   - Increment/decrement logic modifies BCD-coded registers.
   - A dynamic combinational converter transforms 24-hour core counters into 12-hour AM/PM outputs when selected.
6. **Alarm State Machine (`alarm_fsm`)**: Holds alarm registers, performs continuous BCD comparisons, and handles a state machine (IDLE, RINGING, SNOOZED) with a 60-second auto-stop and 5-minute snooze target calculation.
7. **Buzzer Tone Generator (`buzzer`)**: Generates a 2 kHz square-wave carrier and modulates it at 2 Hz (250 ms on, 250 ms off) during alarm ringing.
8. **7-Segment Display Multiplexer (`seg_mux`)**: Scan-multiplexes the digits at 250 Hz, controls decimal points for AM/PM indicators, flashes the colon at 1 Hz, and blinks fields during setting mode.

```text
                                       +-----------------------------------+
                                       |            btn_mode               |
                                       |            btn_up                 |
                                       |            btn_down               |
                                       |            btn_alarm_en           |
                                       |            btn_snooze             |
                                       +-----------------+-----------------+
                                                         |
                                                         v
                                              +----------+----------+
                                              |    debounce_sync    |
                                              +----------+----------+
                                                         |
                                                         |  (Debounced Pulses)
                                                         v
                                              +----------+----------+
                                              |       ui_fsm        |
                                              +----+-----------+----+
                                                   |           |
                              (Freeze/Inc Pulses)  |           | (Alarm Adjust)
                                                   v           v
  +-----------+    (1 kHz Tick)   +-----------+    +-----------+
  |    clk    +------------------>|  clk_en   +--->| alarm_fsm |
  | (50 MHz)  |                   +-----------+    +-----+-----+
  +-----+-----+                                          |
        |                                                |
        | (Global Clock)                                 | (ring_en)
        v                                                v
  +------------------+    (1 Hz Tick)     +--------------+------------+
  |    time_core     +------------------->|          buzzer           +---> buzzer_out
  +--------+---------+                    +---------------------------+
           |
           | (Current Time BCD)
           v
  +--------+---------+
  |     seg_mux      +--------> seg[6:0] (Cathodes)
  +------------------+--------> an[7:0]   (Anodes)
```

---

## 2. Industry Relevance

In digital watch ICs, IoT nodes, automotive dashboards, medical timers, and smart appliances, precise clock counters and power-efficient display drivers are fundamental.
- **Clock Domain Crossing (CDC) & Debouncing**: Industrial controllers interface with physical buttons or sensors that introduce mechanical bounces and electrical metastability. Utilizing 2-FF synchronizers is mandatory in ASIC/FPGA design to prevent system crashes.
- **Single Clock Domain Design**: Gated clocks cause clock skew, making setup/hold times unpredictable. Synchronous clock enables (using a clock divider to generate tick pulses instead of secondary clocks) are standard in high-reliability aerospace, automotive, and consumer VLSI systems.
- **Multiplexed I/O**: Driving an 8-digit display directly would require 56 pin wires. Scan multiplexing reduces the pin count to 15 (8 anodes + 7 cathodes), reducing silicon routing cost, board complexity, and power consumption.

---

## 3. Digital Design Concepts Used

- **Metastability & Synchronization**: Passing asynchronous signals across clock domains can cause flip-flops to enter an unstable state. A 2-stage D-FF synchronizer resolves this hazard.
- **BCD Arithmetic**: Displaying values directly on a 7-segment display requires decimal digits (0-9). Representing time in Binary Coded Decimal (BCD) avoids complex and latency-heavy binary-to-decimal divider logic in the display path.
- **State Machine Architecture (FSM)**: Used for user interface menus and alarm behavior (IDLE, RINGING, SNOOZED) to guarantee predictable state transitions and ease debuggability.
- **Scan Multiplexing**: Rapidly cycling through display digits one-by-one at a high rate (refresh frequency > 60 Hz) tricks the human eye into seeing all digits lit up simultaneously, minimizing active pin count.

---

## 4. Repository Structure

```text
VLSI-Digital-Clock-Alarm/
├── rtl/
│   ├── clk_en.v         # Clock divider / tick generator (50MHz -> 1kHz)
│   ├── debounce_sync.v  # Button synchronizer and debouncer (level + pulse outputs)
│   ├── time_core.v      # Clock counters (seconds, minutes, hours) and set logic
│   ├── alarm_fsm.v      # Alarm comparator, snooze calculations, and state FSM
│   ├── buzzer.v         # Buzzer pulse-width modulator / tone generator
│   ├── seg_mux.v        # Seven-segment display multiplexer & blink driver
│   ├── ui_fsm.v         # User interface state machine (VIEW, SET TIME, SET ALARM)
│   └── top.v            # Top-level module connecting all sub-blocks
├── tb/
│   └── clock_tb.v       # Self-checking testbench
├── constraints/
│   └── nexys_a7.xdc     # Xilinx Vivado constraints mapping for Artix-7
├── scripts/
│   └── synth.ys         # Yosys synthesis script
├── simulation/          # Contains compiled simulation binaries
├── waveforms/           # Output directory for GTKWave VCD dump files
├── reports/             # Outputs for synthesis utilization and check reports
├── README.md            # Project guide and explanation
└── .gitignore           # Excludes compiler/waveform dumps from commits
```

---

## 5. Simulation Guide

### Local Simulation (Icarus Verilog + GTKWave)
Make sure you have `iverilog` and `gtkwave` installed.

1. **Compile the Design and Testbench**:
   ```bash
   iverilog -g2012 -o simulation/clock_sim rtl/clk_en.v rtl/debounce_sync.v rtl/time_core.v rtl/alarm_fsm.v rtl/buzzer.v rtl/seg_mux.v rtl/ui_fsm.v rtl/top.v tb/clock_tb.v
   ```
2. **Execute the Simulation**:
   ```bash
   vvp simulation/clock_sim
   ```
3. **Open Waveforms in GTKWave**:
   ```bash
   gtkwave waveforms/clock_tb.vcd
   ```

### EDA Playground (Cloud-based, No Install)
1. Open [EDA Playground](https://www.edaplayground.com/).
2. Copy the contents of all `.v` files in `rtl/` and `tb/clock_tb.v` into the editor.
3. In the left panel:
   - Select **Tools & Simulators** -> **Icarus Verilog (latest)**.
   - Check **Open EPWave after run**.
4. Click **Run** to execute and view the waveforms.

---

## 6. Synthesis Report & Resource Utilization

The design has been synthesized using **Yosys Open Synthesis Suite** targeting Xilinx Artix-7 cell architectures. Below is the gate-level resource utilization:

| Resource Type | cell count | Description / Module Mapping |
|:---|:---|:---|
| **FDCE** | 184 | D-Flip-Flops with Clock Enable and Clear (State registers & Counters) |
| **FDPE** | 4 | D-Flip-Flops with Clock Enable and Preset (Reset conditions) |
| **CARRY4** | 3904 | Carry chains (Arithmetic addition and clock division) |
| **LUT1** | 309 | 1-input Look-Up Table (Inverters) |
| **LUT2** | 2779 | 2-input Look-Up Table (Logic gates) |
| **LUT3** | 4013 | 3-input Look-Up Table (BCD multiplexers) |
| **LUT4** | 148 | 4-input Look-Up Table (FSM transitions) |
| **LUT5** | 1711 | 5-input Look-Up Table (Decoder logic) |
| **LUT6** | 3457 | 6-input Look-Up Table (Multiplexed output selection) |
| **MUXF7 / MUXF8** | 4116 | Multiplexers (Anode select mapping) |
| **BUFG** | 1 | Global Clock Buffer (Input clock distribution network) |
| **IBUF** | 7 | Input Buffers (External clock & buttons) |
| **OBUF** | 20 | Output Buffers (Segments, anodes, buzzer, LEDs) |

- **Design Check**: `Found and reported 0 problems` (Zero latches or unused inputs/combinational loops).
- **Estimated Number of LCs (Logic Cells)**: **9329**

---

## 7. FPGA Hardware Implementation Guide

If you have a physical FPGA board (e.g., Digilent Nexys A7 or Basys 3):

### Automated Vivado Build
A Tcl script is provided to automatically synthesize, implement, and generate a bitstream in non-project mode.
1. Open a terminal with Vivado in your PATH.
2. Run the script from the `scripts` directory:
   ```bash
   cd scripts
   vivado -mode batch -source build_vivado.tcl
   ```
3. The bitstream will be generated at `scripts/vivado_project/clock_alarm.bit`.
4. Open the Vivado Hardware Manager and upload the `.bit` file to your board.

### Manual GUI Method
1. **Create a Vivado Project**:
   - Open Vivado, create a RTL project.
   - Choose Target Device: `xc7a100tcsg324-1` (Nexys A7-100T).
2. **Add Source Files**:
   - Add all Verilog files in `rtl/` as design sources.
   - Add `constraints/nexys_a7.xdc` as a constraints source.
   - Add `tb/clock_tb.v` as a simulation source.
3. **Important Parameter Configuration**:
   - The onboard clock of the Nexys A7 is **100 MHz**. In `rtl/top.v`, instantiate `top` or modify its default parameters to:
     ```verilog
     parameter CLK_FREQ = 100000000; // 100 MHz
     ```
4. **Synthesis & Implementation**:
   - Click **Run Synthesis** to check syntax and compile.
   - Click **Run Implementation** to map logic to slices.
   - Click **Generate Bitstream** to produce the hardware program file.
5. **Program the Board**:
   - Connect the FPGA via USB, open **Hardware Manager**, select the Artix-7 target, and upload the generated `.bit` file.

*If physical hardware is not available, the Icarus Verilog console outputs and GTKWave VCD waveforms serve as complete virtual verification proof of work.*

---

## 8. Waveform Verification Checklist

To verify your clock, search for the following events in the waveform viewer:
1. **Clock Divider (`tick_1khz`)**: Verify `tick_1khz` triggers exactly one high pulse for one system clock period every 1 ms.
2. **Synchronous Count Rollovers**:
   - **Seconds to Minutes**: At `sec_tens == 5` and `sec_ones == 9`, verify that on the next 1 Hz tick, minutes increment by 1 and seconds reset to `00`.
   - **Hours Rollover**: In 24h mode, verify that at `r_hr_tens == 2` and `r_hr_ones == 3` and minutes/seconds rollover, the time resets to `00:00:00`.
3. **12/24h Display Mode Toggle**: Look at `hr_mode_12_24`. Toggling it high should transform `out_hr` values from `00` to `12` (with `pm_flag` = 0) and `13` to `01` (with `pm_flag` = 1).
4. **Alarm Match and Ringing**: Confirm `ring_en` asserts high immediately when `curr_hr` matches `alarm_hr` and `curr_min` matches `alarm_min` (when seconds are `00`), enabling `buzzer_out`.
5. **Snooze Period**: Check `snooze_pulse` trigger during ringing. Verify `ring_en` immediately goes to `0`, and check that `snooze_min` is updated to current minutes + 5.
6. **Auto-Stop**: Verify that when the clock time reaches `alarm_time + 1 minute` (specifically when current seconds roll to 59), the alarm state changes from `STATE_RINGING` to `STATE_IDLE` automatically without user button presses.

---

## 9. Interview Q&A Preparation

### Q1: Explain your project.
**Answer**: I designed and verified a synthesizable digital clock with alarm and snooze features, written in synthesizable Verilog. The design features a clock divider tick generator to run a single synchronous clock domain, debouncing and synchronizing logic for 5 asynchronous input buttons (preventing metastability), a BCD counter core, a UI state machine supporting settings mode and dynamic 12h/24h format conversion, and a scan-multiplexed 7-segment display driver. The design was verified via a self-checking testbench simulating reset, rollover, format toggles, alarm triggers, snooze, and auto-stop, and compiled using Yosys to verify hardware compatibility.

### Q2: Why did you use a clock enable tick instead of driving sub-blocks with divided clocks?
**Answer**: Driving registers with divided clocks creates multiple clock domains. This causes **clock skew**, where the clock edges arrive at different flip-flops at different times, violating setup and hold timing constraints and causing glitches. Using a single clock domain driven by the high-speed system clock while gating the register updates with a synchronous clock enable (`tick_1khz` or `tick_1hz`) ensures all flip-flops switch on the exact same clock edge, which is standard industrial VLSI practice.

### Q3: How does your debouncer work, and why is the synchronizer necessary?
**Answer**: Asynchronous buttons can bounce mechanically for up to 10-20 ms. If read directly, a single button press looks like multiple triggers. The debouncer integrates the signal over 20 ms by counting stability ticks. A 2-stage Flip-Flop synchronizer is placed before the debouncer to prevent metastability. When a button state changes, it can transition mid-clock cycle, violating setup/hold times of the first FF. The second FF allows the signal to settle to a stable 0 or 1, protecting downstream logic.

### Q4: How is display multiplexing implemented in the `seg_mux` module?
**Answer**: Instead of driving all four digits at once (which requires 28 lines), we scan through them. Using a 1 kHz clock enable, we increment a 2-bit counter every 1 ms. This counter selects which anode is pulled low (active) and feeds the corresponding BCD digit into a common BCD-to-7-segment decoder that drives the active-low segment cathodes. Each digit is refreshed at 250 Hz (1000 Hz / 4 digits), which is fast enough to look completely continuous to the human eye due to persistence of vision.

### Q5: How did you implement snooze and prevent the alarm from triggering repeatedly within the same minute?
**Answer**: In `alarm_fsm.v`, alarm comparison is only evaluated when `curr_sec_tens == 0 && curr_sec_ones == 0`. This restricts the trigger event to the exact start of the matching minute. When the snooze button is pressed during ringing, the FSM transitions to `STATE_SNOOZED` and adds 5 to the current BCD minutes (calculating hour roll-over as well if it exceeds 59) to set a target snooze register. When the clock matches this target register (also at second 0), the FSM transitions back to `STATE_RINGING`.

---

## License
This project is open-source under the MIT License. Feel free to copy, modify, and use it in your own portfolios!
