## Basys 3 Pin Constraints - Dual-Axis Solar Tracking System
## Board: Digilent Basys 3 (Artix-7 xc7a35tcpg236-1)

## 100 MHz System Clock
set_property -dict { PACKAGE_PIN W5   IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]

## Switches
## sw[0] = SW0 (0: Automatic, 1: Manual)
## sw[1] = SW1 (0: IDLE / 90 deg home, 1: Active)
set_property -dict { PACKAGE_PIN V17  IOSTANDARD LVCMOS33 } [get_ports {sw[0]}]
set_property -dict { PACKAGE_PIN V16  IOSTANDARD LVCMOS33 } [get_ports {sw[1]}]

## Pushbuttons
set_property -dict { PACKAGE_PIN U18  IOSTANDARD LVCMOS33 } [get_ports btn_c]
set_property -dict { PACKAGE_PIN T18  IOSTANDARD LVCMOS33 } [get_ports btn_u]
set_property -dict { PACKAGE_PIN U17  IOSTANDARD LVCMOS33 } [get_ports btn_d]
set_property -dict { PACKAGE_PIN W19  IOSTANDARD LVCMOS33 } [get_ports btn_l]
set_property -dict { PACKAGE_PIN T17  IOSTANDARD LVCMOS33 } [get_ports btn_r]

## Pmod Header JA -> 4x Digital LDR Sensors
## JA1: Sag Ust (TR)
## JA2: Sol Ust (TL)
## JA3: Sag Alt (BR)
## JA4: Sol Alt (BL)
set_property -dict { PACKAGE_PIN J1   IOSTANDARD LVCMOS33 } [get_ports ldr_tr]
set_property -dict { PACKAGE_PIN L2   IOSTANDARD LVCMOS33 } [get_ports ldr_tl]
set_property -dict { PACKAGE_PIN J2   IOSTANDARD LVCMOS33 } [get_ports ldr_br]
set_property -dict { PACKAGE_PIN G2   IOSTANDARD LVCMOS33 } [get_ports ldr_bl]

## Pmod Header JB -> 2x SG90 Servo PWM Outputs
## JB1: Yatay / Azimuth Servo (pwm_az)
## JB2: Dikey / Elevation Servo (pwm_el)
set_property -dict { PACKAGE_PIN A14  IOSTANDARD LVCMOS33 } [get_ports pwm_az]
set_property -dict { PACKAGE_PIN A16  IOSTANDARD LVCMOS33 } [get_ports pwm_el]

## LEDs
## led[0..3]: LDR isik durumu (TR, TL, BR, BL)
## led[5..4]: FSM durumu (00:IDLE, 01:AUTO_TRACK, 10:AUTO_LOCK, 11:MANUAL)
set_property -dict { PACKAGE_PIN U16  IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN E19  IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN U19  IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN V19  IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
set_property -dict { PACKAGE_PIN W18  IOSTANDARD LVCMOS33 } [get_ports {led[4]}]
set_property -dict { PACKAGE_PIN U15  IOSTANDARD LVCMOS33 } [get_ports {led[5]}]

## 7-Segment Display (Basys 3 onboard 4-digit display, active-low)
set_property -dict { PACKAGE_PIN W7   IOSTANDARD LVCMOS33 } [get_ports {seg[0]}]
set_property -dict { PACKAGE_PIN W6   IOSTANDARD LVCMOS33 } [get_ports {seg[1]}]
set_property -dict { PACKAGE_PIN U8   IOSTANDARD LVCMOS33 } [get_ports {seg[2]}]
set_property -dict { PACKAGE_PIN V8   IOSTANDARD LVCMOS33 } [get_ports {seg[3]}]
set_property -dict { PACKAGE_PIN U5   IOSTANDARD LVCMOS33 } [get_ports {seg[4]}]
set_property -dict { PACKAGE_PIN V5   IOSTANDARD LVCMOS33 } [get_ports {seg[5]}]
set_property -dict { PACKAGE_PIN U7   IOSTANDARD LVCMOS33 } [get_ports {seg[6]}]

set_property -dict { PACKAGE_PIN U2   IOSTANDARD LVCMOS33 } [get_ports {an[0]}]
set_property -dict { PACKAGE_PIN U4   IOSTANDARD LVCMOS33 } [get_ports {an[1]}]
set_property -dict { PACKAGE_PIN V4   IOSTANDARD LVCMOS33 } [get_ports {an[2]}]
set_property -dict { PACKAGE_PIN W4   IOSTANDARD LVCMOS33 } [get_ports {an[3]}]

## Pmod Header JC -> 16x2 HD44780 LCD (4-bit mode, RW tied to GND)
## JC1 (K17): LCD Pin 4  (RS)
## JC2 (M18): LCD Pin 6  (E)
## JC3 (N17): LCD Pin 11 (D4) -> lcd_d[0]
## JC4 (P18): LCD Pin 12 (D5) -> lcd_d[1]
## JC7 (L17): LCD Pin 13 (D6) -> lcd_d[2]
## JC8 (M19): LCD Pin 14 (D7) -> lcd_d[3]
set_property -dict { PACKAGE_PIN K17  IOSTANDARD LVCMOS33 } [get_ports lcd_rs]
set_property -dict { PACKAGE_PIN M18  IOSTANDARD LVCMOS33 } [get_ports lcd_e]
set_property -dict { PACKAGE_PIN N17  IOSTANDARD LVCMOS33 } [get_ports {lcd_d[0]}]
set_property -dict { PACKAGE_PIN P18  IOSTANDARD LVCMOS33 } [get_ports {lcd_d[1]}]
set_property -dict { PACKAGE_PIN L17  IOSTANDARD LVCMOS33 } [get_ports {lcd_d[2]}]
set_property -dict { PACKAGE_PIN M19  IOSTANDARD LVCMOS33 } [get_ports {lcd_d[3]}]

## Configuration Voltage
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
