set script_dir [file dirname [file normalize [info script]]]
set base_dir   [file normalize "$script_dir/.."]
set proj_name  "two_ip_release"
set proj_dir   "$base_dir/build/$proj_name"
set repo_dir   "$base_dir/ip_repo"
set top_dir    "$base_dir/src/two_ip_release"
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

set p_clk100   [create_bd_port -dir I -type clk -freq_hz 100000000 clk100]
set p_rst      [create_bd_port -dir I -type rst rst]
set_property CONFIG.POLARITY ACTIVE_HIGH $p_rst
set p_sw       [create_bd_port -dir I -from 1 -to 0 sw]
set p_rx       [create_bd_port -dir I uart_rx_pin]
set p_tx       [create_bd_port -dir O uart_tx_pin]
set p_vovr     [create_bd_port -dir I vio_baud_ovr]
set p_vsel     [create_bd_port -dir I -from 1 -to 0 vio_baud_sel]
set p_vdec     [create_bd_port -dir I vio_dec_comma]
set p_busy     [create_bd_port -dir O busy_led]
set p_err      [create_bd_port -dir O err_led]
set p_uerr     [create_bd_port -dir O uart_err_led]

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

connect_bd_net -net net_clk100 $p_clk100 [get_bd_pins uart_fifo_ip_0/clk] [get_bd_pins decimal_calc_core_ip_0/clk]
connect_bd_net -net net_rst    $p_rst    [get_bd_pins uart_fifo_ip_0/rst] [get_bd_pins decimal_calc_core_ip_0/rst]

connect_bd_net -net net_sw_baud   $p_sw   [get_bd_pins uart_fifo_ip_0/sw_baud]
connect_bd_net -net net_uart_rx   $p_rx   [get_bd_pins uart_fifo_ip_0/uart_rx_pin]
connect_bd_net -net net_uart_tx   [get_bd_pins uart_fifo_ip_0/uart_tx_pin] $p_tx
connect_bd_net -net net_vio_ovr   $p_vovr [get_bd_pins uart_fifo_ip_0/vio_baud_ovr]
connect_bd_net -net net_vio_sel   $p_vsel [get_bd_pins uart_fifo_ip_0/vio_baud_sel]
connect_bd_net -net net_vio_dec   $p_vdec [get_bd_pins decimal_calc_core_ip_0/vio_dec_comma]

connect_bd_net -net net_rx_fifo_data  [get_bd_pins uart_fifo_ip_0/rx_fifo_data]  [get_bd_pins decimal_calc_core_ip_0/rx_fifo_data]
connect_bd_net -net net_rx_fifo_empty [get_bd_pins uart_fifo_ip_0/rx_fifo_empty] [get_bd_pins decimal_calc_core_ip_0/rx_fifo_empty]
connect_bd_net -net net_rx_fifo_rd    [get_bd_pins decimal_calc_core_ip_0/rx_fifo_rd] [get_bd_pins uart_fifo_ip_0/rx_fifo_rd]

connect_bd_net -net net_tx_fifo_wr    [get_bd_pins decimal_calc_core_ip_0/tx_fifo_wr]   [get_bd_pins uart_fifo_ip_0/tx_fifo_wr]
connect_bd_net -net net_tx_fifo_data  [get_bd_pins decimal_calc_core_ip_0/tx_fifo_data] [get_bd_pins uart_fifo_ip_0/tx_fifo_data]
connect_bd_net -net net_tx_fifo_full  [get_bd_pins uart_fifo_ip_0/tx_fifo_full]  [get_bd_pins decimal_calc_core_ip_0/tx_fifo_full]

connect_bd_net -net net_busy_led     [get_bd_pins decimal_calc_core_ip_0/busy_led] $p_busy
connect_bd_net -net net_err_led      [get_bd_pins decimal_calc_core_ip_0/err_led]  $p_err
connect_bd_net -net net_uart_err_led [get_bd_pins uart_fifo_ip_0/uart_err_led]     $p_uerr

regenerate_bd_layout
validate_bd_design
save_bd_design

set bd_file [get_files calc_system.bd]
make_wrapper -files $bd_file -top
set wrapper_file "$proj_dir/${proj_name}.gen/sources_1/bd/calc_system/hdl/calc_system_wrapper.v"
add_files -norecurse [list $wrapper_file "$top_dir/reset_sync.v" "$top_dir/calculator_top.v"]
set_property top calculator_top [current_fileset]

import_files -fileset constrs_1 -norecurse $xdc_src
import_files -fileset sim_1 -norecurse $sim_src
set_property top tb_two_ip_system [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "RELEASE TWO-IP PROJECT CREATED: $proj_dir/${proj_name}.xpr"
close_project
exit 0
