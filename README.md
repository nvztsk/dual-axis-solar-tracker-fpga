# Dual-Axis Solar Tracking System (Basys 3 FPGA — VHDL)

[![FPGA](https://img.shields.io/badge/FPGA-Basys%203%20(Artix--7%20XC7A35T)-003366?style=for-the-badge)](https://digilent.com/reference/programmable-logic/basys-3/start)
[![HDL](https://img.shields.io/badge/HDL-Modular%20VHDL-0055A5?style=for-the-badge)]()
[![Vivado](https://img.shields.io/badge/Tool-Xilinx%20Vivado-F5A623?style=for-the-badge)]()
[![YouTube](https://img.shields.io/badge/Demo-YouTube%20Video-FF0000?style=for-the-badge&logo=youtube&logoColor=white)](https://www.youtube.com/watch?v=ejTT_2egSGU)

**Marmara University · Department of Electrical & Electronics Engineering**  
**Course:** EE2003 — Digital Design Laboratory (Section 1 · Group 4 · Fall 2026–2027)

### Demo Video
▶ **Watch the full hardware demonstration on YouTube:** https://www.youtube.com/watch?v=ejTT_2egSGU

---

## Project Overview

Fixed solar panels lose efficiency as the sun's azimuth and elevation angles change throughout the day. This project implements a complete **Dual-Axis Solar Tracking System** in modular synthesizable **IEEE VHDL** (`std_logic_1164` & `numeric_std`) on a **Digilent Basys 3 (Artix-7 XC7A35T)** FPGA board.

### Key Features
- **4-Corner Optical Sensing (`Pmod JA`):** Four bare photoresistors (LDRs: `TR`, `TL`, `BR`, `BL`) behind a 3D-printed cross-shaped shadow baffle, interfaced via 3.3 V resistive voltage dividers.
- **Flicker-Immune Input Conditioning:** 2-FF metastability synchronizers + counter-based debouncers (**50 ms** for LDRs to reject 50 Hz lab light flicker; **10 ms** for pushbuttons and switches).
- **4-State Synchronous FSM (`control_fsm.vhd`):** Clean Moore FSM running on a single 100 MHz clock domain (`IDLE`, `AUTO_TRACK`, `AUTO_LOCK`, `MANUAL`).
- **Saturating 8-Bit Angle Counters (`axis_counter.vhd`):** Hardware-enforced mechanical limits (**0°–180°** azimuth, **15°–165°** elevation, **90°** home position on reset/`IDLE`).
- **Glitch-Free 50 Hz Servo PWM (`Pmod JB`):** Drives two **SG90** micro servos (`0.60 ms` = 0°, `1.500 ms` = 90°, `2.40 ms` = 180°; exact `1,000 ticks/deg`) powered from an isolated **external 5 V supply with common GND**.
- **Dual Live Displays + LEDs:**
  - **Onboard 4-Digit 7-Segment Display (~190 Hz):** Displays mode & 8-way direction (`IdLE`, `Auto`, `A-U/d/L/r`, `nAn`, `n-U/d/L/r`).
  - **16×2 HD44780 Parallel LCD (`Pmod JC`, 4-bit write-only, `RW = GND`):** Displays live mode name (`MODE: IDLE / AUTO TRACK / AUTO LOCK / MANUAL`) and real-time servo angles (`AZ:090   EL:090`).
  - **Onboard LEDs (`LD0–LD5`):** Live LDR illumination (`LD0–LD3`) and binary FSM state (`LD5:LD4`).

---

## Hardware Architecture & Pinout (Basys 3)

| Interface | Basys 3 Pins | Description |
| :--- | :--- | :--- |
| **Clock & Reset** | `W5` (`clk`), `U18` (`BTNC`) | 100 MHz system clock; synchronous reset to 90° home |
| **Mode Switches** | `V16` (`SW1`), `V17` (`SW0`) | `SW1=0`: IDLE · `SW1=1, SW0=0`: Auto · `SW1=1, SW0=1`: Manual |
| **Manual Buttons** | `T18` (`U`), `U17` (`D`), `W19` (`L`), `T17` (`R`) | Directional manual control with opposite-button cancellation |
| **4x LDR Sensors** | `J1` (`JA1`), `L2` (`JA2`), `J2` (`JA3`), `G2` (`JA4`) | Top-Right (`TR`), Top-Left (`TL`), Bottom-Right (`BR`), Bottom-Left (`BL`) |
| **2x SG90 Servos** | `A14` (`JB1`), `A16` (`JB2`) | Horizontal Azimuth (`pwm_az`), Vertical Elevation (`pwm_el`) — External 5V + Common GND |
| **16×2 Parallel LCD** | `K17` (`JC1`), `M18` (`JC2`), `N17/P18/L17/M19` (`JC3/4/7/8`) | `RS`, `E`, `D4–D7` (`RW` tied to `GND` for 3.3 V FPGA safety) |
| **7-Seg & LEDs** | `W7..U7`, `U2..W4`, `U16..U15` | Onboard 4-digit 7-segment display + 6 status LEDs |

---

## Vivado Post-Implementation Results (VHDL · Artix-7 `xc7a35tcpg236-1`)

| Metric | Result | Notes |
| :--- | :--- | :--- |
| **Slice LUTs** | `366 / 20,800` (**1.76%**) | Includes full 16×2 LCD FSM & division-free BCD converter |
| **Slice Flip-Flops** | `486 / 41,600` (**1.17%**) | **0 Latches** (100% clean synchronous VHDL RTL) |
| **DSP48E1 Slices** | `2 / 90` (**2.22%**) | Auto-inferred for `angle × 1000` in dual PWM generators |
| **Block RAM (BRAM)** | `0 / 50` (**0.00%**) | Pure register & combinational logic |
| **Timing (100 MHz)** | **WNS = +3.153 ns**, **WHS = +0.156 ns** | **0 failing endpoints** (`Fmax ≈ 146.1 MHz`) |
| **Total On-Chip Power** | **0.095 W (95 mW)** | 23 mW dynamic, 72 mW static (`Tj = 25.5 °C`) |

---

## Repository Structure

```text
├── README.md                                  # Project overview & setup guide
├── create_project.tcl                         # One-command Vivado VHDL project generator for Basys 3
├── EE2003_Group4_Solar_Tracker_Report.pdf     # Full 12-page technical report (FSM, wiring, XSIM, Vivado results)
├── src/
│   ├── solar_tracker_top.vhd                  # Top-level entity (configurable polarity & axis inversion generics)
│   ├── control_fsm.vhd                        # 4-state synchronous Moore FSM (IDLE, AUTO_TRACK, AUTO_LOCK, MANUAL)
│   ├── direction_logic.vhd                    # 4-corner LDR sum comparator & Auto/Manual MUX
│   ├── axis_counter.vhd                       # Saturating 8-bit angle counter (0-180° / 15-165°, 90° home)
│   ├── servo_pwm.vhd                          # Glitch-free 50 Hz (20 ms) SG90 PWM generator
│   ├── clock_enable_gen.vhd                   # Synchronous 50 Hz step enable generator
│   ├── sync_debounce.vhd                      # 2-FF synchronizer + glitch-rejection debouncer
│   ├── seven_seg_driver.vhd                   # ~190 Hz 4-digit 7-segment display driver
│   └── lcd16x2_driver.vhd                     # HD44780 4-bit write-only 16×2 LCD controller
├── constrs/
│   └── basys3_solar_tracker.xdc               # Complete Basys 3 pin & 100 MHz clock constraints
└── sim/
    ├── tb_servo_pwm.vhd                       # Unit VHDL testbench for 50 Hz PWM pulses
    └── tb_solar_tracker_top.vhd               # Full-system VHDL testbench (all 4 FSM modes & limits)
```

---

## Quick Start in Xilinx Vivado

1. Clone this repository:
   ```bash
   git clone https://github.com/nvztsk/dual-axis-solar-tracker-fpga.git
   ```
2. Open **Xilinx Vivado** and run the following command in the **Tcl Console** (adjusting the path to your cloned folder):
   ```tcl
   source /path/to/dual-axis-solar-tracker-fpga/create_project.tcl
   ```
3. Run **Behavioral Simulation** (`tb_solar_tracker_top`), or click **Generate Bitstream → Open Hardware Manager → Program Device** to deploy directly to a Basys 3 board.
