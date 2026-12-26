set script_dir [file dirname [file normalize [info script]]]
set base_dir   [file normalize "$script_dir/.."]
set proj_name  "debug_vio_ila"
set proj_dir   "$base_dir/build/$proj_name"
set repo_dir   "$base_dir/ip_repo"
set xdc_src    "$base_dir/constraints/arty_a7_35t.xdc"
set sim_src    "$base_dir/sim/tb_two_ip_system.v"
set part_id    "xc7a35ticsg324-1L"
set board_id   "digilentinc.com:arty-a7-35:part0:1.1"

file delete -force $proj_dir
create_project -force $proj_name $proj_dir -part $part_id
catch { set_property board_part $board_id [current_project] }

set_property ip_repo_paths [list $repo_dir] [current_project]
update_ip_catalog -rebuild

create_bd_design "calc_system"

set p_clk100 [create_bd_port -dir I -type clk -freq_hz 100000000 clk100]
set p_rst    [create_bd_port -dir I -type rst btn_rst]
set_property CONFIG.POLARITY ACTIVE_HIGH $p_rst
set p_sw     [create_bd_port -dir I -from 1 -to 0 sw]
set p_rx     [create_bd_port -dir I uart_rx_pin]
set p_tx     [create_bd_port -dir O uart_tx_pin]
set p_led    [create_bd_port -dir O -from 3 -to 0 led]

set u_uart [create_bd_cell -type ip -vlnv actvn.edu.vn:user:uart_fifo_ip:1.0 uart_fifo_ip_0]
set_property -dict [list \
    CONFIG.CLK_FREQ_HZ {100000000} \
    CONFIG.FIFO_AW     {4} \
    CONFIG.LED_STRETCH {5000000} \
] $u_uart

set u_calc [create_bd_cell -type ip -vlnv actvn.edu.vn:user:decimal_calc_core_ip:1.0 decimal_calc_core_ip_0]
set_property -dict [list \
    CONFIG.LED_STRETCH {5000000} \
    CONFIG.DEC_CHAR    {46} \
] $u_calc

set u_rst [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 proc_sys_reset_0]
set_property -dict [list \
    CONFIG.C_AUX_RESET_HIGH {1} \
] $u_rst

set u_one [create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant:1.1 xlconstant_1]
set_property -dict [list CONFIG.CONST_WIDTH {1} CONFIG.CONST_VAL {1}] $u_one

set u_ledcat [create_bd_cell -type ip -vlnv xilinx.com:ip:xlconcat:2.1 xlconcat_led]
set_property -dict [list CONFIG.NUM_PORTS {4}] $u_ledcat

set u_vio [create_bd_cell -type ip -vlnv xilinx.com:ip:vio:3.0 vio_0]
set_property -dict [list \
    CONFIG.C_NUM_PROBE_OUT      {4} \
    CONFIG.C_PROBE_OUT0_WIDTH   {1} \
    CONFIG.C_PROBE_OUT0_INIT_VAL {0x0} \
    CONFIG.C_PROBE_OUT1_WIDTH   {1} \
    CONFIG.C_PROBE_OUT1_INIT_VAL {0x0} \
    CONFIG.C_PROBE_OUT2_WIDTH   {2} \
    CONFIG.C_PROBE_OUT2_INIT_VAL {0x0} \
    CONFIG.C_PROBE_OUT3_WIDTH   {1} \
    CONFIG.C_PROBE_OUT3_INIT_VAL {0x0} \
    CONFIG.C_NUM_PROBE_IN       {11} \
    CONFIG.C_PROBE_IN0_WIDTH    {2} \
    CONFIG.C_PROBE_IN1_WIDTH    {3} \
    CONFIG.C_PROBE_IN2_WIDTH    {3} \
    CONFIG.C_PROBE_IN3_WIDTH    {1} \
    CONFIG.C_PROBE_IN4_WIDTH    {24} \
    CONFIG.C_PROBE_IN5_WIDTH    {1} \
    CONFIG.C_PROBE_IN6_WIDTH    {24} \
    CONFIG.C_PROBE_IN7_WIDTH    {1} \
    CONFIG.C_PROBE_IN8_WIDTH    {40} \
    CONFIG.C_PROBE_IN9_WIDTH    {2} \
    CONFIG.C_PROBE_IN10_WIDTH   {16} \
] $u_vio

set u_ila [create_bd_cell -type ip -vlnv xilinx.com:ip:ila:6.2 ila_0]
set_property -dict [list \
    CONFIG.C_MONITOR_TYPE       {Native} \
    CONFIG.C_DATA_DEPTH         {2048} \
    CONFIG.C_NUM_OF_PROBES      {16} \
    CONFIG.C_EN_STRG_QUAL       {1} \
    CONFIG.C_ADV_TRIGGER        {true} \
    CONFIG.C_PROBE0_WIDTH       {8} \
    CONFIG.C_PROBE1_WIDTH       {1} \
    CONFIG.C_PROBE2_WIDTH       {8} \
    CONFIG.C_PROBE3_WIDTH       {1} \
    CONFIG.C_PROBE4_WIDTH       {3} \
    CONFIG.C_PROBE5_WIDTH       {3} \
    CONFIG.C_PROBE6_WIDTH       {3} \
    CONFIG.C_PROBE7_WIDTH       {6} \
    CONFIG.C_PROBE8_WIDTH       {3} \
    CONFIG.C_PROBE9_WIDTH       {24} \
    CONFIG.C_PROBE10_WIDTH      {24} \
    CONFIG.C_PROBE11_WIDTH      {1} \
    CONFIG.C_PROBE12_WIDTH      {40} \
    CONFIG.C_PROBE13_WIDTH      {2} \
    CONFIG.C_PROBE14_WIDTH      {1} \
    CONFIG.C_PROBE15_WIDTH      {1} \
] $u_ila

connect_bd_net -net net_clk100 \
    $p_clk100 \
    [get_bd_pins proc_sys_reset_0/slowest_sync_clk] \
    [get_bd_pins uart_fifo_ip_0/clk] \
    [get_bd_pins decimal_calc_core_ip_0/clk] \
    [get_bd_pins vio_0/clk] \
    [get_bd_pins ila_0/clk]

connect_bd_net -net net_btn_rst    $p_rst [get_bd_pins proc_sys_reset_0/ext_reset_in]
connect_bd_net -net net_vio_rst    [get_bd_pins vio_0/probe_out0] [get_bd_pins proc_sys_reset_0/aux_reset_in]
connect_bd_net -net net_dcm_locked [get_bd_pins xlconstant_1/dout] [get_bd_pins proc_sys_reset_0/dcm_locked]

connect_bd_net -net net_sys_rst \
    [get_bd_pins proc_sys_reset_0/peripheral_reset] \
    [get_bd_pins uart_fifo_ip_0/rst] \
    [get_bd_pins decimal_calc_core_ip_0/rst]

connect_bd_net -net net_sw_baud  $p_sw [get_bd_pins uart_fifo_ip_0/sw_baud]
connect_bd_net -net net_uart_rx  $p_rx [get_bd_pins uart_fifo_ip_0/uart_rx_pin]
connect_bd_net -net net_uart_tx  [get_bd_pins uart_fifo_ip_0/uart_tx_pin] $p_tx

connect_bd_net -net net_rx_fifo_data  [get_bd_pins uart_fifo_ip_0/rx_fifo_data]  [get_bd_pins decimal_calc_core_ip_0/rx_fifo_data]
connect_bd_net -net net_rx_fifo_empty [get_bd_pins uart_fifo_ip_0/rx_fifo_empty] [get_bd_pins decimal_calc_core_ip_0/rx_fifo_empty]
connect_bd_net -net net_rx_fifo_rd    [get_bd_pins decimal_calc_core_ip_0/rx_fifo_rd] [get_bd_pins uart_fifo_ip_0/rx_fifo_rd]

connect_bd_net -net net_tx_fifo_wr    [get_bd_pins decimal_calc_core_ip_0/tx_fifo_wr]   [get_bd_pins uart_fifo_ip_0/tx_fifo_wr]   [get_bd_pins ila_0/probe3]
connect_bd_net -net net_tx_fifo_data  [get_bd_pins decimal_calc_core_ip_0/tx_fifo_data] [get_bd_pins uart_fifo_ip_0/tx_fifo_data] [get_bd_pins ila_0/probe2]
connect_bd_net -net net_tx_fifo_full  [get_bd_pins uart_fifo_ip_0/tx_fifo_full]  [get_bd_pins decimal_calc_core_ip_0/tx_fifo_full]

connect_bd_net -net net_ready_led    [get_bd_pins proc_sys_reset_0/peripheral_aresetn] [get_bd_pins xlconcat_led/In0]
connect_bd_net -net net_busy_led     [get_bd_pins decimal_calc_core_ip_0/busy_led]     [get_bd_pins xlconcat_led/In1]
connect_bd_net -net net_err_led      [get_bd_pins decimal_calc_core_ip_0/err_led]      [get_bd_pins xlconcat_led/In2]
connect_bd_net -net net_uart_err_led [get_bd_pins uart_fifo_ip_0/uart_err_led]         [get_bd_pins xlconcat_led/In3]
connect_bd_net -net net_led_bus      [get_bd_pins xlconcat_led/dout]                   $p_led

connect_bd_net -net net_vio_baud_ovr  [get_bd_pins vio_0/probe_out1] [get_bd_pins uart_fifo_ip_0/vio_baud_ovr]
connect_bd_net -net net_vio_baud_sel  [get_bd_pins vio_0/probe_out2] [get_bd_pins uart_fifo_ip_0/vio_baud_sel]
connect_bd_net -net net_vio_dec_comma [get_bd_pins vio_0/probe_out3] [get_bd_pins decimal_calc_core_ip_0/vio_dec_comma]

connect_bd_net -net dbg_active_baud_sel [get_bd_pins uart_fifo_ip_0/active_baud_sel]      [get_bd_pins vio_0/probe_in0]
connect_bd_net -net dbg_rx_byte         [get_bd_pins uart_fifo_ip_0/dbg_rx_byte]          [get_bd_pins ila_0/probe0]
connect_bd_net -net dbg_rx_valid        [get_bd_pins uart_fifo_ip_0/dbg_rx_valid]         [get_bd_pins ila_0/probe1]

connect_bd_net -net dbg_ctrl_st   [get_bd_pins decimal_calc_core_ip_0/dbg_ctrl_st]   [get_bd_pins vio_0/probe_in1]  [get_bd_pins ila_0/probe4]
connect_bd_net -net dbg_parser_st [get_bd_pins decimal_calc_core_ip_0/dbg_parser_st] [get_bd_pins ila_0/probe5]
connect_bd_net -net dbg_alu_st    [get_bd_pins decimal_calc_core_ip_0/dbg_alu_st]    [get_bd_pins ila_0/probe6]
connect_bd_net -net dbg_line_len  [get_bd_pins decimal_calc_core_ip_0/dbg_line_len]  [get_bd_pins ila_0/probe7]

connect_bd_net -net dbg_op        [get_bd_pins decimal_calc_core_ip_0/dbg_op]        [get_bd_pins vio_0/probe_in2]  [get_bd_pins ila_0/probe8]
connect_bd_net -net dbg_a_neg     [get_bd_pins decimal_calc_core_ip_0/dbg_a_neg]     [get_bd_pins vio_0/probe_in3]
connect_bd_net -net dbg_a_mag     [get_bd_pins decimal_calc_core_ip_0/dbg_a_mag]     [get_bd_pins vio_0/probe_in4]  [get_bd_pins ila_0/probe9]
connect_bd_net -net dbg_b_neg     [get_bd_pins decimal_calc_core_ip_0/dbg_b_neg]     [get_bd_pins vio_0/probe_in5]
connect_bd_net -net dbg_b_mag     [get_bd_pins decimal_calc_core_ip_0/dbg_b_mag]     [get_bd_pins vio_0/probe_in6]  [get_bd_pins ila_0/probe10]
connect_bd_net -net dbg_res_neg   [get_bd_pins decimal_calc_core_ip_0/dbg_res_neg]   [get_bd_pins vio_0/probe_in7]  [get_bd_pins ila_0/probe11]
connect_bd_net -net dbg_res_mag   [get_bd_pins decimal_calc_core_ip_0/dbg_res_mag]   [get_bd_pins vio_0/probe_in8]  [get_bd_pins ila_0/probe12]
connect_bd_net -net dbg_err_code  [get_bd_pins decimal_calc_core_ip_0/dbg_err_code]  [get_bd_pins vio_0/probe_in9]  [get_bd_pins ila_0/probe13]
connect_bd_net -net dbg_calc_cnt  [get_bd_pins decimal_calc_core_ip_0/dbg_calc_cnt]  [get_bd_pins vio_0/probe_in10]
connect_bd_net -net dbg_p_done    [get_bd_pins decimal_calc_core_ip_0/dbg_p_done]    [get_bd_pins ila_0/probe14]
connect_bd_net -net dbg_a_done    [get_bd_pins decimal_calc_core_ip_0/dbg_a_done]    [get_bd_pins ila_0/probe15]

regenerate_bd_layout
validate_bd_design
save_bd_design

set bd_file [get_files calc_system.bd]
make_wrapper -files $bd_file -top
set wrapper_file "$proj_dir/${proj_name}.gen/sources_1/bd/calc_system/hdl/calc_system_wrapper.v"
add_files -norecurse $wrapper_file
set_property top calc_system_wrapper [current_fileset]

import_files -fileset constrs_1 -norecurse $xdc_src
import_files -fileset sim_1 -norecurse $sim_src
set_property top tb_two_ip_system [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "DEBUG VIO/ILA PROJECT CREATED: $proj_dir/${proj_name}.xpr"
close_project
exit 0
