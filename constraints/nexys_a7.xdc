## =============================================================================
## Xilinx Vivado Constraints File (.xdc)
## Target Board: Digilent Nexys A7-100T (Artix-7 XC7A100TCSG324-1)
## Project Name: VLSI Digital Clock with Alarm Functionality
## =============================================================================

## -----------------------------------------------------------------------------
## 1. System Clock Pin (100 MHz oscillator on Nexys A7)
## Note: If running on Nexys A7, remember to set CLK_FREQ = 100000000 in top.
## -----------------------------------------------------------------------------
set_property -dict { PACKAGE_PIN E3    IOSTANDARD LVCMOS33 } [get_ports { clk }];
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports { clk }];

## -----------------------------------------------------------------------------
## 2. Asynchronous Active-Low Reset (Red CPU RESET Button)
## -----------------------------------------------------------------------------
set_property -dict { PACKAGE_PIN C12   IOSTANDARD LVCMOS33 } [get_ports { rst_n }];

## -----------------------------------------------------------------------------
## 3. Push-Button Controls (Active High, Pulled Down on Board)
## -----------------------------------------------------------------------------
set_property -dict { PACKAGE_PIN N17   IOSTANDARD LVCMOS33 } [get_ports { btn_mode     }]; # BTNC (Center)
set_property -dict { PACKAGE_PIN M18   IOSTANDARD LVCMOS33 } [get_ports { btn_up       }]; # BTNU (Up)
set_property -dict { PACKAGE_PIN P18   IOSTANDARD LVCMOS33 } [get_ports { btn_down     }]; # BTND (Down)
set_property -dict { PACKAGE_PIN P17   IOSTANDARD LVCMOS33 } [get_ports { btn_alarm_en }]; # BTNL (Left)
set_property -dict { PACKAGE_PIN M17   IOSTANDARD LVCMOS33 } [get_ports { btn_snooze   }]; # BTNR (Right)

## -----------------------------------------------------------------------------
## 4. Seven-Segment Display Outputs (Active-Low Cathodes CA-CG)
## -----------------------------------------------------------------------------
set_property -dict { PACKAGE_PIN T10   IOSTANDARD LVCMOS33 } [get_ports { seg[0] }]; # CA
set_property -dict { PACKAGE_PIN R10   IOSTANDARD LVCMOS33 } [get_ports { seg[1] }]; # CB
set_property -dict { PACKAGE_PIN K16   IOSTANDARD LVCMOS33 } [get_ports { seg[2] }]; # CC
set_property -dict { PACKAGE_PIN K13   IOSTANDARD LVCMOS33 } [get_ports { seg[3] }]; # CD
set_property -dict { PACKAGE_PIN P15   IOSTANDARD LVCMOS33 } [get_ports { seg[4] }]; # CE
set_property -dict { PACKAGE_PIN T11   IOSTANDARD LVCMOS33 } [get_ports { seg[5] }]; # CF
set_property -dict { PACKAGE_PIN L18   IOSTANDARD LVCMOS33 } [get_ports { seg[6] }]; # CG
set_property -dict { PACKAGE_PIN H15   IOSTANDARD LVCMOS33 } [get_ports { dp     }]; # DP (Active Low)

## -----------------------------------------------------------------------------
## 5. Seven-Segment Display Digit Selectors (Active-Low Anodes AN0-AN7)
## -----------------------------------------------------------------------------
set_property -dict { PACKAGE_PIN J17   IOSTANDARD LVCMOS33 } [get_ports { an[0] }]; # AN0
set_property -dict { PACKAGE_PIN J18   IOSTANDARD LVCMOS33 } [get_ports { an[1] }]; # AN1
set_property -dict { PACKAGE_PIN T9    IOSTANDARD LVCMOS33 } [get_ports { an[2] }]; # AN2
set_property -dict { PACKAGE_PIN J14   IOSTANDARD LVCMOS33 } [get_ports { an[3] }]; # AN3
set_property -dict { PACKAGE_PIN P14   IOSTANDARD LVCMOS33 } [get_ports { an[4] }]; # AN4 (Disabled)
set_property -dict { PACKAGE_PIN T14   IOSTANDARD LVCMOS33 } [get_ports { an[5] }]; # AN5 (Disabled)
set_property -dict { PACKAGE_PIN K2    IOSTANDARD LVCMOS33 } [get_ports { an[6] }]; # AN6 (Disabled)
set_property -dict { PACKAGE_PIN U13   IOSTANDARD LVCMOS33 } [get_ports { an[7] }]; # AN7 (Disabled)

## -----------------------------------------------------------------------------
## 6. LED Indicators
## -----------------------------------------------------------------------------
set_property -dict { PACKAGE_PIN H17   IOSTANDARD LVCMOS33 } [get_ports { colon      }]; # LED0 (Colon indicator)
set_property -dict { PACKAGE_PIN K15   IOSTANDARD LVCMOS33 } [get_ports { led_alarm  }]; # LED1 (Alarm active LED)
set_property -dict { PACKAGE_PIN J13   IOSTANDARD LVCMOS33 } [get_ports { led_snooze }]; # LED2 (Snooze active flashing LED)

## -----------------------------------------------------------------------------
## 7. PWM Buzzer Output and Audio Amplifier Control
## -----------------------------------------------------------------------------
set_property -dict { PACKAGE_PIN D14   IOSTANDARD LVCMOS33 } [get_ports { buzzer_out }]; # AUD_PWM (PWM audio output)
set_property -dict { PACKAGE_PIN D12   IOSTANDARD LVCMOS33 } [get_ports { aud_sd     }]; # AUD_SD (Active-low shutdown, drive high to enable)
