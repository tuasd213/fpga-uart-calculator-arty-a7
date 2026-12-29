<div align="center">

# UART-Controlled Fixed-Point Decimal Calculator on Arty A7-35T FPGA

<p>
  <b>🇬🇧 English</b> &nbsp;|&nbsp; <a href="README.vi.md">🇻🇳 Tiếng Việt</a>
</p>

<p>
  <img src="https://img.shields.io/badge/FPGA-Artix--7%20XC7A35T-blue" alt="FPGA">
  <img src="https://img.shields.io/badge/Board-Digilent%20Arty%20A7--35T-0078D4" alt="Board">
  <img src="https://img.shields.io/badge/HDL-Verilog-2ea44f" alt="Verilog">
  <img src="https://img.shields.io/badge/Tool-AMD%20Vivado%202025.2-orange" alt="Vivado">
  <img src="https://img.shields.io/badge/DSP%20%2F%20BRAM-0%20%2F%200-brightgreen" alt="0 DSP 0 BRAM">
  <img src="https://img.shields.io/badge/Clock-100%20MHz%20(WNS%20%2B2.626ns)-success" alt="Timing">
  <img src="https://img.shields.io/badge/Tests-97%2F97%20PASS-brightgreen" alt="Tests">
  <img src="https://img.shields.io/badge/License-MIT-lightgrey" alt="MIT License">
</p>

<p>
  A pure-RTL, DSP-free, BRAM-free signed decimal calculator with 2-digit half-away-from-zero rounding controlled over UART, packaged as <b>two independent IP-XACT Custom IPs</b> and verified on the <b>Digilent Arty A7-35T</b> FPGA board.
</p>

<img src="docs/images/hardware_demo.jpg" width="680" alt="Arty A7-35T Real Hardware Demo with Vivado 2025.2 and PuTTY">

</div>

---

## Project Information

| Field | Details |
|---|---|
| **Project Title** | UART-Controlled Pocket Calculator Design on FPGA (*Thiết kế Máy tính bỏ túi điều khiển qua UART*) |
| **Author** | **La Quang Tuấn** (Student ID: `DT070248`) |
| **Advisor** | **M.Sc. Nguyễn Thanh Ngọc** (*ThS. Nguyễn Thanh Ngọc*) |
| **Course** | Basic Internship 2 (*Thực tập cơ sở 2* — Course Code: `DT1DVTT2`) |
| **Institution** | Faculty of Electronics & Microelectronics, Academy of Cryptography Techniques (ACTVN), Hanoi, Vietnam |
| **Target Hardware** | Digilent Arty A7-35T (`xc7a35ticsg324-1L`, 100 MHz system clock) |
| **EDA Toolchain** | AMD Vivado Design Suite 2025.2 (IP Packager, IP Integrator, XSim, Hardware Manager) & PuTTY |

### Demo Video & Full Technical Report

- **Live Hardware Demo Video (YouTube):** [Watch on YouTube](https://www.youtube.com/watch?v=hJ2_0rHQJKY)
- **Full Project Report (PDF, 64 pages, Vietnamese):** [`docs/Bao_cao_TTCS2_UART_Calculator_ArtyA7.pdf`](docs/Bao_cao_TTCS2_UART_Calculator_ArtyA7.pdf)

---

## Key Features & Engineering Highlights

- **Exact Signed Decimal Fixed-Point Arithmetic (`0.01` resolution):**
  - Sign-magnitude representation ($S = 100$): 24-bit operand magnitudes ($\pm 99{,}999.99$) and 40-bit result magnitude (supports up to $99{,}999.99^2 = 9{,}999{,}998{,}000.00$ without overflow).
  - Eliminates IEEE-754 binary representation artifacts (e.g., `0.1+0.2=` yields exact `0.30`).
  - Supports all 5 arithmetic operations (`+`, `-`, `*`, `/`, `%`), accepts both `.` and `,` as decimal separators, applies **half-away-from-zero** rounding to 2 decimal places, and suppresses `-0.00`.
- **Two Reusable, Independently Packaged IP-XACT Custom IPs:**
  - `uart_fifo_ip`: UART 8N1 transceiver with **16x oversampling**, falling-edge start detection (`rx_fall`, preventing phantom frames after framing errors/breaks), 16-bit **phase-accumulator (NCO)** clock-enable baud generator (`115200`, `921600`, `9600`, `57600` bps — error `< 0.34%`), 2-FF `ASYNC_REG` synchronizers, and dual 16x8 **FWFT Distributed LUTRAM FIFOs**.
  - `decimal_calc_core_ip`: Decoupled from physical UART via clean FIFO handshakes; integrates line-buffer controller (32x8 LUTRAM), single-FSM shift-and-add parser, **shared-register sequential ALU** (shift-add multiply + restoring divide), **40-cycle Double-Dabble** binary-to-BCD converter, response formatter, and live debug probes.
- **Ultra-Compact Hardware & Clean Timing Closure:**
  - **0 DSP48E1 slices**, **0 BRAM tiles**, **0 Latches**, and **0 Vivado Methodology DRC violations**.
  - Entire 2-IP release system uses only **974 LUTs (4.68%)** and **491 FFs (1.18%)** on Artix-7, achieving **WNS = +2.626 ns** ($F_{\max} \approx 135.6\text{ MHz}$) at 100 MHz — adding only **+2 LUT / +6 FF** overhead compared to the monolithic RTL baseline (`+6 FF` from expanding the two LED pulse stretchers from 23-bit to 26-bit).
- **Interactive Terminal Experience & Full Verification:**
  - Prints `CALC READY` banner on reset, live character echo, `Backspace` editing, line clear (`c`/`C`), execute on `=` or `Enter`, raw 40-bit hexadecimal output (`x`/`X`), and clean exception handling (`ERR: DIV0`, `ERR: OVF`, `ERR: SYNTAX`) with LED status indicators.
  - Verified across **4 automated XSim testbench suites (97/97 PASS)** and **6 real-time on-chip VIO/ILA scenarios** on the Arty A7-35T board.

---

## System Architecture

### Dataflow & Custom IP Decomposition

```text
                +------------------------- uart_fifo_ip -------------------------+
                |  uart_rx (16x) -> sync_fifo (RX 16x8 LUTRAM, FWFT)             |
PC (PuTTY) <==> |  baud_gen (16-bit NCO)          ^                              |
  UART 8N1      |  uart_tx       <- sync_fifo (TX 16x8 LUTRAM, FWFT)             |
                +---------------------|------------------|-----------------------+
                                      | rx_fifo_*        | tx_fifo_*
                                      v                  |
                +------------------- decimal_calc_core_ip -----------------------+
                |  calc_ctrl (32x8 RAM) -> expr_parser -> alu (0 DSP) -> resp_fmt|
                |                                              + bin2bcd (40 ck) |
                +----------------------------------------------------------------+
```

| Custom IP (`VLNV`) | Internal Verilog Modules | Configurable GUI Parameters |
|---|---|---|
| `actvn.edu.vn:user:uart_fifo_ip:1.0` | `uart_fifo_ip`, `baud_gen`, `uart_rx`, `uart_tx`, `sync_fifo` (RX & TX), `uart_pulse_stretch` | `CLK_FREQ_HZ`, `FIFO_AW`, `LED_STRETCH` |
| `actvn.edu.vn:user:decimal_calc_core_ip:1.0` | `decimal_calc_core_ip`, `calc_ctrl`, `expr_parser`, `alu`, `resp_fmt`, `bin2bcd`, `calc_pulse_stretch` | `DEC_CHAR`, `LED_STRETCH` |

<p align="center">
  <img src="docs/images/block_design_two_ip.jpg" width="620" alt="Two Custom IP Block Design"><br>
  <em>Vivado IP Integrator Block Design of the clean 2-IP release system (<code>calc_system.bd</code>)</em>
</p>

<p align="center">
  <img src="docs/images/ip_catalog.jpg" width="620" alt="Custom IPs in Vivado IP Catalog"><br>
  <em>Both packaged Custom IPs verified via <code>ipx::check_integrity</code> in the Vivado IP Catalog</em>
</p>

### Deterministic Sequential ALU Latency (`100 MHz`)

| Operation | Clock Cycles | Execution Time @ 100 MHz | Notes |
|---|---:|---:|---|
| Addition / Subtraction (`+`, `-`) | 2 | 0.02 µs | Single-cycle magnitude add/sub + sign normalization |
| Division / Modulo (`/`, `%`) | 52 | 0.52 µs | 48-cycle restoring division + rounding + sign |
| Multiplication (`*`) | 76 | 0.76 µs | 24-cycle shift-add + reuses 48-cycle divider (`/100`) |
| Divide by Zero (`ERR: DIV0`) | 1 | 0.01 µs | Immediate zero-divisor detection in `S_IDLE` |

---

## Post-Route Hardware Results (`xc7a35ticsg324-1L` @ 100 MHz)

All metrics are extracted directly from Vivado 2025.2 post-route implementation reports stored in [`reports/`](reports/).

| Metric | Monolithic RTL Baseline | Two-IP Release (`calculator_top`) | Overhead / Delta | VIO/ILA Debug Config |
|---|---:|---:|---:|---:|
| **Slice LUTs** (avail. 20,800) | 972 (4.67%) | **974 (4.68%)** | +2 (+0.2%) | 5,903 |
| **LUTRAM** | 18 | **18** | 0 | — |
| **Flip-Flops** (avail. 41,600) | 485 (1.17%) | **491 (1.18%)** | +6 (+1.2%) | 8,417 |
| **BRAM (RAMB36)** | **0** | **0** | 0 | 7.5 |
| **DSP48E1** | **0** | **0** | 0 | 0 |
| **Latches / Methodology DRC** | 0 / 0 | **0 / 0** | 0 | — |
| **WNS (Setup Slack)** | +2.625 ns | **+2.626 ns** | +0.001 ns | +0.946 ns |
| **WHS (Hold Slack)** | +0.092 ns | **+0.037 ns** | met | met |
| **Estimated $F_{\max}$** | 135.6 MHz | **135.6 MHz** | +0.0 MHz | 110.4 MHz |
| **Total On-Chip Power** | 0.069 W | **0.069 W** | 0 mW (Low conf.) | 0.117 W |

<p align="center">
  <img src="docs/images/util_two_ip.png" width="46%" alt="Utilization Summary">
  &nbsp;
  <img src="docs/images/timing_two_ip.png" width="49%" alt="Timing Summary">
</p>

---

## Verification Results

### 1. Automated Multi-Level Simulation (Vivado XSim — 97/97 PASS)

| Level | Testbench | Scope | Sim Time | Status |
|---|---|---|---:|---|
| Baseline RTL | [`sim/tb_top.v`](sim/tb_top.v) | Full monolithic RTL verification (32 expressions, rounding, boundaries, errors, HEX) | 6.76 ms | **32 / 32 PASS** |
| Level 1 (Unit) | [`sim/tb_uart_fifo_ip.v`](sim/tb_uart_fifo_ip.v) | Standalone `uart_fifo_ip` (115200/921600/9600 baud, FWFT, 17-byte TX full, frame error, VIO override) | 1.55 ms | **10 / 10 PASS** |
| Level 2 (Unit) | [`sim/tb_decimal_calc_core_ip.v`](sim/tb_decimal_calc_core_ip.v) | Standalone `decimal_calc_core_ip` (5 ops, cycle-accurate ALU timing, backpressure, Backspace, HEX) | 18.58 µs | **15 / 15 PASS** |
| Level 3 (System) | [`sim/tb_two_ip_system.v`](sim/tb_two_ip_system.v) | End-to-end 2-IP integration over UART 8N1 (32 core cases + dynamic VIO comma, baud switch, soft reset) | 9.33 ms | **40 / 40 PASS** |

### 2. Real-Time On-Chip Verification (Arty A7-35T + PuTTY + VIO/ILA)

<p align="center">
  <img src="docs/images/vio_th1.jpg" width="47%" alt="VIO Verification TH1">
  &nbsp;
  <img src="docs/images/ila_waveform_th1.jpg" width="49%" alt="ILA 100 MHz Waveform TH1"><br>
  <em>Live VIO register inspection & 100 MHz ILA capture for <code>3.5*2.25</code> (<code>=</code> / <code>Enter</code> -> <code>7.88</code>; <code>a=350, b=225, res=788</code>)</em>
</p>

<p align="center">
  <img src="docs/images/putty_decimals.jpg" width="31%" alt="PuTTY Decimals">
  &nbsp;
  <img src="docs/images/putty_rounding.jpg" width="31%" alt="PuTTY Rounding">
  &nbsp;
  <img src="docs/images/putty_errors.jpg" width="31%" alt="PuTTY Error Handling"><br>
  <em>Real-time PuTTY test sessions: signed decimals & modulo (left), half-away-from-zero rounding (center), exception recovery (right)</em>
</p>

---

## Repository Structure

```text
fpga-uart-calculator-arty-a7/
├── README.md                          # English documentation
├── README.vi.md                       # Vietnamese documentation
├── LICENSE                            # MIT License
├── .gitignore                         # Vivado / XSim ignore rules
├── ip_repo/                           # Packaged Custom IPs (IP-XACT + clean Verilog RTL)
│   ├── uart_fifo_ip/                  # Custom IP 1 (6 Verilog files + component.xml + xgui)
│   └── decimal_calc_core_ip/          # Custom IP 2 (7 Verilog files + component.xml + xgui)
├── src/
│   ├── two_ip_release/                # Top-level release wrapper (calculator_top.v, reset_sync.v)
│   └── rtl_baseline/                  # Monolithic RTL baseline (12 Verilog files)
├── constraints/
│   └── arty_a7_35t.xdc                # Pinout & 100 MHz clock constraints for Arty A7-35T
├── sim/                               # 4 self-checking XSim testbenches (97/97 PASS)
├── scripts/                           # Portable relative-path Vivado Tcl scripts
│   ├── package_ips.tcl                # Re-package both Custom IPs into ip_repo/
│   ├── build_release_project.tcl      # Rebuild 2-IP release Vivado project
│   ├── build_debug_vio_ila.tcl        # Rebuild 2-IP + VIO/ILA debug Vivado project
│   └── run_all_sim.tcl                # Run all 4 XSim testbenches automatically
├── bitstreams/                        # Pre-built ready-to-flash .bit & .ltx files
├── reports/                           # Post-route Vivado utilization, timing, power, DRC reports
└── docs/
    ├── Bao_cao_TTCS2_UART_Calculator_ArtyA7.pdf
    └── images/                        # Hardware photos, Block Design, VIO/ILA, PuTTY screenshots
```

---

## Quick Start & Usage

### Option 1: Instant Test on Arty A7-35T (Pre-Built Bitstream)

1. Connect the **Digilent Arty A7-35T** to your PC via a single Micro-USB cable on port `J10` (`PROG/UART`).
2. Set slide switches `SW1:SW0 = 00` (`115200` baud).
3. Open **Vivado Hardware Manager** $\rightarrow$ connect target `xc7a35t_0` $\rightarrow$ **Program Device**:
   - **Release mode:** select [`bitstreams/calculator_release.bit`](bitstreams/calculator_release.bit).
   - **VIO/ILA Debug mode:** select [`bitstreams/calculator_debug_vio_ila.bit`](bitstreams/calculator_debug_vio_ila.bit) and probes file [`bitstreams/calculator_debug_vio_ila.ltx`](bitstreams/calculator_debug_vio_ila.ltx).
4. Open **PuTTY** on the FTDI Virtual COM Port: `115200 baud`, `8-N-1`, `Flow control: None`, `Local echo: Force off`.
5. Press `BTN0` — `LD4` lights up green and PuTTY prints `CALC READY`.

#### Board Controls & Terminal Commands

| Control / Input | Function |
|---|---|
| `BTN0` (`D9`) | System reset (async-assert, sync-deassert; reprints `CALC READY`) |
| `SW1:SW0` (`C11:A8`) | Baud rate selector: `00` = 115200, `01` = 921600, `10` = 9600, `11` = 57600 bps |
| `LD4`..`LD7` (`H5, J5, T9, T10`) | `LD4`: Ready (`~rst`), `LD5`: Busy (50 ms pulse), `LD6`: Calc Error, `LD7`: UART/FIFO Error |
| `[-]A op [-]B=` or `Enter` | Evaluate decimal expression (`+`, `-`, `*`, `/`, `%`, accepts `.` or `,`) |
| `[-]A op [-]Bx` (or `X`) | Evaluate and print raw 40-bit magnitude in HEX, with leading `-` if negative (e.g., `1.5+1x` $\rightarrow$ `0x00000000FA`) |
| `Backspace` / `c` (or `C`) | Delete last character / clear current input line |

### Option 2: Run All 4 Simulation Suites (Vivado XSim)

```bash
vivado -mode batch -source scripts/run_all_sim.tcl
```

### Option 3: Rebuild Vivado Projects from Scratch (Portable on Any Machine)

```bash
# 1. (Optional) Re-package both Custom IPs into ip_repo/
vivado -mode batch -source scripts/package_ips.tcl

# 2. Rebuild the clean 2-IP release project (build/two_ip_release/two_ip_release.xpr)
vivado -mode batch -source scripts/build_release_project.tcl

# 3. Rebuild the VIO/ILA hardware verification project (build/debug_vio_ila/debug_vio_ila.xpr)
vivado -mode batch -source scripts/build_debug_vio_ila.tcl
```

---

## License

This project is released under the [MIT License](LICENSE).
