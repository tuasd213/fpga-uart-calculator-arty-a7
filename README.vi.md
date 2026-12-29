<div align="center">

# Thiết kế Máy tính bỏ túi số thập phân điều khiển qua UART trên FPGA Arty A7-35T

<p>
  <a href="README.md">🇬🇧 English</a> &nbsp;|&nbsp; <b>🇻🇳 Tiếng Việt</b>
</p>

<p>
  <img src="https://img.shields.io/badge/FPGA-Artix--7%20XC7A35T-blue" alt="FPGA">
  <img src="https://img.shields.io/badge/Board-Digilent%20Arty%20A7--35T-0078D4" alt="Board">
  <img src="https://img.shields.io/badge/HDL-Verilog-2ea44f" alt="Verilog">
  <img src="https://img.shields.io/badge/Tool-AMD%20Vivado%202025.2-orange" alt="Vivado">
  <img src="https://img.shields.io/badge/DSP%20%2F%20BRAM-0%20%2F%200-brightgreen" alt="0 DSP 0 BRAM">
  <img src="https://img.shields.io/badge/Clock-100%20MHz%20(WNS%20%2B2.626ns)-success" alt="Timing">
  <img src="https://img.shields.io/badge/Testbench-97%2F97%20PASS-brightgreen" alt="Tests">
  <img src="https://img.shields.io/badge/License-MIT-lightgrey" alt="MIT License">
</p>

<p>
  Hệ thống máy tính bỏ túi số thập phân có dấu thuần RTL (làm tròn 2 chữ số sau dấu phẩy theo quy tắc nửa ra xa 0), điều khiển qua giao tiếp UART, được tự thiết kế và đóng gói thành <b>hai khối Custom IP độc lập chuẩn IP-XACT</b>, đạt <b>0 DSP48E1 / 0 BRAM</b> và kiểm chứng thực tế trên bo mạch <b>Digilent Arty A7-35T</b>.
</p>

<img src="docs/images/hardware_demo.jpg" width="680" alt="Thực nghiệm trên kit FPGA Digilent Arty A7-35T cùng Vivado 2025.2 và PuTTY">

</div>

---

## Thông tin đồ án

| Hạng mục | Nội dung |
|---|---|
| **Tên đề tài** | Thiết kế Máy tính bỏ túi điều khiển qua UART |
| **Sinh viên thực hiện** | **La Quang Tuấn** — Mã SV: `DT070248` |
| **Giảng viên hướng dẫn** | **ThS. Nguyễn Thanh Ngọc** |
| **Học phần** | Thực tập cơ sở 2 — Mã học phần: `DT1DVTT2` |
| **Đơn vị** | Khoa Điện tử – Vi mạch, Học viện Kỹ thuật Mật mã (ACTVN), Hà Nội — 2026 |
| **Phần cứng mục tiêu** | Digilent Arty A7-35T (`xc7a35ticsg324-1L`, xung nhịp hệ thống 100 MHz) |
| **Công cụ thực hiện** | AMD Vivado Design Suite 2025.2 (IP Packager, IP Integrator, XSim, Hardware Manager) & PuTTY |

### Video Demo & Báo cáo đầy đủ

- **Video Demo thực tế trên kit Arty A7-35T (YouTube):** [Xem Video Demo trên YouTube](https://www.youtube.com/watch?v=hJ2_0rHQJKY)
- **Tệp báo cáo cuối kỳ (PDF, 64 trang):** [`docs/Bao_cao_TTCS2_UART_Calculator_ArtyA7.pdf`](docs/Bao_cao_TTCS2_UART_Calculator_ArtyA7.pdf)

---

## Điểm nổi bật của thiết kế

- **Tính toán số thập phân dấu phẩy cố định thuần RTL (độ phân giải `0,01`):**
  - Biểu diễn dấu – độ lớn với hệ số tỉ lệ $S = 100$: toán hạng đầu vào 24 bit ($\pm 99.999{,}99$), kết quả 40 bit (tính chính xác tới biên cực đại $99.999{,}99^2 = 9.999.998.000{,}00$ không tràn).
  - Không phát sinh sai số biểu diễn nhị phân như số dấu phẩy động IEEE-754 (ví dụ `0.1+0.2=` ra đúng `0.30`).
  - Hỗ trợ đủ 5 phép toán (`+`, `-`, `*`, `/`, `%`), chấp nhận cả dấu chấm `.` lẫn dấu phẩy `,`, làm tròn 2 chữ số thập phân theo quy tắc **nửa ra xa 0** và triệt tiêu hoàn toàn `-0.00`.
- **Tự thiết kế và đóng gói hai khối Custom IP độc lập chuẩn IP-XACT:**
  - `uart_fifo_ip`: Bộ thu phát UART 8N1 lấy mẫu quá tần số **16×** kèm bắt sườn xuống `rx_fall` (chống Start bit giả sau lỗi khung/Break), tạo baud bằng **bộ cộng pha 16 bit (NCO)** phát xung *clock-enable* (4 mức `115200`, `921600`, `9600`, `57600` bps, sai số `< 0,34%`), đồng bộ 2-FF `ASYNC_REG` và hai hàng đợi **FIFO 16×8 FWFT dùng Distributed LUTRAM**.
  - `decimal_calc_core_ip`: Lõi tính toán tách biệt hoàn toàn khỏi tầng vật lý UART qua giao diện FIFO thuần; gồm bộ điều khiển dòng lệnh (`32×8` LUTRAM), bộ phân tích cú pháp tái sử dụng 1 FSM (nhân 10/100 bằng dịch bit + cộng), **ALU tuần tự dùng chung thanh ghi** (nhân dịch–cộng + chia Restoring), bộ đổi nhị phân sang BCD **Double-Dabble 40 chu kỳ** và bộ định dạng kết quả.
- **Tối ưu phần cứng và định thời 100 MHz:**
  - **0 khối DSP48E1**, **0 khối BRAM**, **0 Latch** và **0 vi phạm Methodology DRC**.
  - Toàn bộ hệ thống phát hành hai Custom IP chỉ tiêu thụ **974 LUT (4,68%)** và **491 FF (1,18%)**, đạt **WNS = +2,626 ns** ($F_{\max} \approx 135{,}6\text{ MHz}$), chỉ tăng **+2 LUT / +6 FF** so với bản RTL gốc nguyên khối (`+6 FF` do mở rộng 2 bộ giãn xung LED từ 23 bit lên 26 bit).
- **Trải nghiệm giao tiếp terminal đầy đủ & kiểm chứng toàn diện:**
  - Tự động in banner `CALC READY` sau reset, echo ký tự, chỉnh sửa bằng `Backspace`, xóa dòng (`c`/`C`), thực thi bằng `=` hoặc `Enter`, xuất mã HEX 40 bit thô (`x`/`X`), phát hiện đủ 3 nhóm lỗi (`ERR: DIV0`, `ERR: OVF`, `ERR: SYNTAX`) kèm 4 đèn LED trạng thái `LD4..LD7`.
  - Vượt qua **97/97 testcase trên Vivado XSim** (4 bộ testbench tự kiểm tra) và **6 kịch bản đo kiểm thời gian thực VIO/ILA** trên kit Arty A7-35T thật.

---

## Kiến trúc hệ thống

### Luồng dữ liệu và phân tách hai Custom IP

```text
                +------------------------- uart_fifo_ip -------------------------+
                |  uart_rx (16x) -> sync_fifo (RX 16x8 LUTRAM, FWFT)             |
PC (PuTTY) <==> |  baud_gen (NCO 16-bit)          ^                              |
  UART 8N1      |  uart_tx       <- sync_fifo (TX 16x8 LUTRAM, FWFT)             |
                +---------------------|------------------|-----------------------+
                                      | rx_fifo_*        | tx_fifo_*
                                      v                  |
                +------------------- decimal_calc_core_ip -----------------------+
                |  calc_ctrl (RAM 32x8) -> expr_parser -> alu (0 DSP) -> resp_fmt|
                |                                              + bin2bcd (40 ck) |
                +----------------------------------------------------------------+
```

| Tên Custom IP (`VLNV`) | Các mô-đun con Verilog | Tham số tùy biến trên GUI |
|---|---|---|
| `actvn.edu.vn:user:uart_fifo_ip:1.0` | `uart_fifo_ip`, `baud_gen`, `uart_rx`, `uart_tx`, `sync_fifo` (RX & TX), `uart_pulse_stretch` | `CLK_FREQ_HZ`, `FIFO_AW`, `LED_STRETCH` |
| `actvn.edu.vn:user:decimal_calc_core_ip:1.0` | `decimal_calc_core_ip`, `calc_ctrl`, `expr_parser`, `alu`, `resp_fmt`, `bin2bcd`, `calc_pulse_stretch` | `DEC_CHAR`, `LED_STRETCH` |

<p align="center">
  <img src="docs/images/block_design_two_ip.jpg" width="620" alt="Sơ đồ Block Design hệ thống 2 Custom IP"><br>
  <em>Sơ đồ Block Design hệ thống phát hành chỉ gồm hai Custom IP (<code>calc_system.bd</code>)</em>
</p>

<p align="center">
  <img src="docs/images/ip_catalog.jpg" width="620" alt="Hai Custom IP trong Vivado IP Catalog"><br>
  <em>Hai Custom IP tự đóng gói vượt qua kiểm tra toàn vẹn <code>ipx::check_integrity</code> trên Vivado IP Catalog</em>
</p>

### Độ trễ xác định của khối ALU tuần tự (tại 100 MHz)

| Phép toán | Số chu kỳ | Thời gian tại 100 MHz | Ghi chú |
|---|---:|---:|---|
| Cộng, trừ (`+`, `-`) | 2 | 0,02 µs | Cộng/trừ độ lớn và chuẩn hóa dấu |
| Chia, lấy dư (`/`, `%`) | 52 | 0,52 µs | Chia Restoring 48 chu kỳ + làm tròn + chốt dấu |
| Nhân (`*`) | 76 | 0,76 µs | Nhân dịch–cộng 24 chu kỳ + tái sử dụng bộ chia 48 chu kỳ chia 100 |
| Chia cho 0 (`ERR: DIV0`) | 1 | 0,01 µs | Phát hiện ngay `b_mag == 0` tại trạng thái `S_IDLE` |

---

## Kết quả triển khai phần cứng (`xc7a35ticsg324-1L` @ 100 MHz)

Toàn bộ số liệu sau Place & Route được trích xuất từ báo cáo Vivado 2025.2 lưu trực tiếp tại thư mục [`reports/`](reports/).

| Thông số | Bản RTL gốc (`top`) | Hệ thống 2 Custom IP (`calculator_top`) | Chênh lệch | Cấu hình kiểm thử VIO/ILA |
|---|---:|---:|---:|---:|
| **Slice LUTs** (tổng 20.800) | 972 (4,67%) | **974 (4,68%)** | +2 (+0,2%) | 5.903 |
| **LUTRAM** | 18 | **18** | 0 | — |
| **Flip-Flop** (tổng 41.600) | 485 (1,17%) | **491 (1,18%)** | +6 (+1,2%) | 8.417 |
| **BRAM (RAMB36)** | **0** | **0** | 0 | 7,5 |
| **DSP48E1** | **0** | **0** | 0 | 0 |
| **Latch / Methodology DRC** | 0 / 0 | **0 / 0** | 0 | — |
| **WNS (Độ dư Setup)** | +2,625 ns | **+2,626 ns** | +0,001 ns | +0,946 ns |
| **WHS (Độ dư Hold)** | +0,092 ns | **+0,037 ns** | Đạt | Đạt |
| **Ước lượng $F_{\max}$** | 135,6 MHz | **135,6 MHz** | +0,0 MHz | 110,4 MHz |
| **Tổng công suất trên chip** | 0,069 W | **0,069 W** | 0 mW (Low conf.) | 0,117 W |

<p align="center">
  <img src="docs/images/util_two_ip.png" width="46%" alt="Báo cáo tài nguyên hệ thống 2 IP">
  &nbsp;
  <img src="docs/images/timing_two_ip.png" width="49%" alt="Báo cáo định thời hệ thống 2 IP">
</p>

---

## Kết quả mô phỏng và thực nghiệm trên mạch thật

### 1. Mô phỏng kiểm chứng phân tầng trên Vivado XSim (97/97 PASS)

| Cấp độ | Tệp Testbench | Phạm vi kiểm chứng | Thời gian mô phỏng | Kết quả |
|---|---|---|---:|---|
| RTL gốc (Nền) | [`sim/tb_top.v`](sim/tb_top.v) | Đối chứng bản nguyên khối (32 biểu thức, làm tròn, biên cực đại, 3 nhóm lỗi, HEX) | 6,76 ms | **32 / 32 PASS** |
| Cấp 1 (Unit) | [`sim/tb_uart_fifo_ip.v`](sim/tb_uart_fifo_ip.v) | Độc lập IP 1 (115200/921600/9600 baud, FWFT, tràn 17 byte, lỗi Stop bit, ghi đè VIO) | 1,55 ms | **10 / 10 PASS** |
| Cấp 2 (Unit) | [`sim/tb_decimal_calc_core_ip.v`](sim/tb_decimal_calc_core_ip.v) | Độc lập IP 2 qua FIFO (5 phép toán, đo chu kỳ ALU, backpressure, Backspace, HEX) | 18,58 µs | **15 / 15 PASS** |
| Cấp 3 (Tích hợp) | [`sim/tb_two_ip_system.v`](sim/tb_two_ip_system.v) | Ghép nối 2 IP qua UART 8N1 (32 ca cơ bản + đổi dấu phẩy, đổi baud động, reset mềm) | 9,33 ms | **40 / 40 PASS** |

### 2. Thực nghiệm trên kit Arty A7-35T (PuTTY + VIO/ILA)

<p align="center">
  <img src="docs/images/vio_th1.jpg" width="47%" alt="Giám sát thanh ghi VIO TH1">
  &nbsp;
  <img src="docs/images/ila_waveform_th1.jpg" width="49%" alt="Sóng ILA 100 MHz TH1"><br>
  <em>Giám sát thanh ghi VIO và bắt sóng ILA ở 100 MHz cho phép nhân <code>3.5*2.25</code> (<code>=</code> / <code>Enter</code> -> <code>7.88</code>; <code>a=350, b=225, res=788</code>)</em>
</p>

<p align="center">
  <img src="docs/images/putty_decimals.jpg" width="31%" alt="Kiểm thử thập phân PuTTY">
  &nbsp;
  <img src="docs/images/putty_rounding.jpg" width="31%" alt="Kiểm thử làm tròn PuTTY">
  &nbsp;
  <img src="docs/images/putty_errors.jpg" width="31%" alt="Kiểm thử bắt lỗi PuTTY"><br>
  <em>Kiểm thử thực tế trên PuTTY: số thập phân & lấy dư (trái), quy tắc làm tròn (giữa), xử lý ngoại lệ & phục hồi sau lỗi (phải)</em>
</p>

---

## Cấu trúc kho mã nguồn

```text
fpga-uart-calculator-arty-a7/
├── README.md                          # Tài liệu tiếng Anh
├── README.vi.md                       # Tài liệu tiếng Việt
├── LICENSE                            # Giấy phép MIT
├── .gitignore                         # Quy tắc loại trừ file tạm Vivado / XSim
├── ip_repo/                           # 2 khối Custom IP đóng gói chuẩn IP-XACT
│   ├── uart_fifo_ip/                  # Custom IP 1 (6 tệp Verilog + component.xml + xgui)
│   └── decimal_calc_core_ip/          # Custom IP 2 (7 tệp Verilog + component.xml + xgui)
├── src/
│   ├── two_ip_release/                # Cấp đỉnh hệ thống phát hành 2 IP (calculator_top.v, reset_sync.v)
│   └── rtl_baseline/                  # Bản RTL nguyên khối đối chứng (12 tệp Verilog)
├── constraints/
│   └── arty_a7_35t.xdc                # Tệp ràng buộc chân & clock 100 MHz cho Arty A7-35T
├── sim/                               # 4 bộ Testbench tự kiểm tra trên XSim (97/97 PASS)
├── scripts/                           # Kịch bản Tcl dùng đường dẫn tương đối (chạy trên mọi máy)
│   ├── package_ips.tcl                # Đóng gói lại 2 Custom IP vào ip_repo/
│   ├── build_release_project.tcl      # Dựng lại project hệ thống phát hành 2 IP
│   ├── build_debug_vio_ila.tcl        # Dựng lại project kiểm thử VIO/ILA
│   └── run_all_sim.tcl                # Chạy tự động cả 4 bộ testbench trên XSim
├── bitstreams/                        # Tệp .bit và .ltx nạp trực tiếp xuống kit Arty A7-35T
├── reports/                           # Báo cáo tài nguyên, định thời, công suất, DRC từ Vivado
└── docs/
    ├── Bao_cao_TTCS2_UART_Calculator_ArtyA7.pdf
    └── images/                        # Ảnh mạch thật, Block Design, VIO/ILA, PuTTY
```

---

## Hướng dẫn sử dụng nhanh

### Cách 1: Nạp và kiểm thử ngay trên kit Arty A7-35T (không cần build lại)

1. Cắm cáp Micro-USB vào cổng `J10` (`PROG/UART`) của bo mạch **Digilent Arty A7-35T**.
2. Gạt công tắc `SW1:SW0 = 00` chọn tốc độ mặc định `115200` baud.
3. Mở **Vivado Hardware Manager** $\rightarrow$ kết nối `xc7a35t_0` $\rightarrow$ **Program Device**:
   - **Bản phát hành 2 IP:** chọn [`bitstreams/calculator_release.bit`](bitstreams/calculator_release.bit).
   - **Bản gỡ lỗi VIO/ILA:** chọn [`bitstreams/calculator_debug_vio_ila.bit`](bitstreams/calculator_debug_vio_ila.bit) kèm tệp dò [`bitstreams/calculator_debug_vio_ila.ltx`](bitstreams/calculator_debug_vio_ila.ltx).
4. Mở **PuTTY** tại cổng COM tương ứng: `115200 baud`, `8-N-1`, `Flow control: None`, tắt `Local echo`.
5. Nhấn `BTN0` — đèn `LD4` sáng xanh và cửa sổ PuTTY tự in dòng chào `CALC READY`.

#### Bảng điều khiển phần cứng & cú pháp lệnh

| Phần cứng / Lệnh nhập | Chức năng |
|---|---|
| `BTN0` (`D9`) | Reset toàn hệ thống (tác động bất đồng bộ, nhả đồng bộ; in lại `CALC READY`) |
| `SW1:SW0` (`C11:A8`) | Chọn tốc độ baud: `00` = 115200, `01` = 921600, `10` = 9600, `11` = 57600 bps |
| `LD4`..`LD7` (`H5, J5, T9, T10`) | `LD4`: Sẵn sàng (`~rst`), `LD5`: Đang tính (50 ms), `LD6`: Lỗi tính toán, `LD7`: Lỗi UART/FIFO |
| `[-]A op [-]B=` hoặc `Enter` | Thực thi phép toán (`+`, `-`, `*`, `/`, `%`, nhận cả `.` và `,`) |
| `[-]A op [-]Bx` (hoặc `X`) | Xuất giá trị nhị phân 40 bit thô dạng HEX, kèm dấu `-` nếu kết quả âm (VD: `1.5+1x` $\rightarrow$ `0x00000000FA`) |
| `Backspace` / `c` (hoặc `C`) | Xóa 1 ký tự vừa gõ / xóa trắng dòng hiện tại |

### Cách 2: Chạy tự động cả 4 bộ mô phỏng XSim

```bash
vivado -mode batch -source scripts/run_all_sim.tcl
```

### Cách 3: Dựng lại toàn bộ project Vivado từ mã nguồn (chạy được trên mọi ổ đĩa)

```bash
# 1. (Tùy chọn) Đóng gói lại 2 Custom IP vào ip_repo/
vivado -mode batch -source scripts/package_ips.tcl

# 2. Dựng project hệ thống phát hành 2 IP (build/two_ip_release/two_ip_release.xpr)
vivado -mode batch -source scripts/build_release_project.tcl

# 3. Dựng project kiểm thử gắn VIO/ILA (build/debug_vio_ila/debug_vio_ila.xpr)
vivado -mode batch -source scripts/build_debug_vio_ila.tcl
```

---

## Giấy phép

Dự án được phát hành theo [Giấy phép MIT](LICENSE).
