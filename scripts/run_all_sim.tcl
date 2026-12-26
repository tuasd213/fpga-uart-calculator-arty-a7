set script_dir [file dirname [file normalize [info script]]]
set base_dir   [file normalize "$script_dir/.."]
set work_dir   "$base_dir/build/sim_work"
file delete -force $work_dir
file mkdir $work_dir

set vivado_bin ""
if {[info exists ::env(XILINX_VIVADO)]} {
    set vivado_bin "$::env(XILINX_VIVADO)/bin"
}

proc find_tool {name vivado_bin} {
    set is_win [expr {$::tcl_platform(platform) eq "windows"}]
    set ext [expr {$is_win ? ".bat" : ""}]
    if {$vivado_bin ne "" && [file exists "$vivado_bin/${name}${ext}"]} {
        return "$vivado_bin/${name}${ext}"
    }
    return [auto_execok $name]
}

set xvlog_bin [find_tool xvlog $vivado_bin]
set xelab_bin [find_tool xelab $vivado_bin]
set xsim_bin  [find_tool xsim  $vivado_bin]

proc run_tb {name files top work_dir xvlog_bin xelab_bin xsim_bin} {
    set tb_dir "$work_dir/$name"
    file mkdir $tb_dir
    cd $tb_dir
    puts "======================================================================"
    puts "  RUNNING SIMULATION: $name ($top)"
    puts "======================================================================"
    eval exec [list $xvlog_bin] $files
    exec $xelab_bin $top -s sim_snap -timescale 1ns/1ps -debug off
    set out [exec $xsim_bin sim_snap -runall]
    puts $out
}

set ip1_files [glob "$base_dir/ip_repo/uart_fifo_ip/src/*.v"]
set ip2_files [glob "$base_dir/ip_repo/decimal_calc_core_ip/src/*.v"]
set rtl_files [glob "$base_dir/src/rtl_baseline/*.v"]

run_tb "01_rtl_baseline" [concat $rtl_files [list "$base_dir/sim/tb_top.v"]] "tb_top" $work_dir $xvlog_bin $xelab_bin $xsim_bin
run_tb "02_unit_ip1" [concat $ip1_files [list "$base_dir/sim/tb_uart_fifo_ip.v"]] "tb_uart_fifo_ip" $work_dir $xvlog_bin $xelab_bin $xsim_bin
run_tb "03_unit_ip2" [concat $ip2_files [list "$base_dir/sim/tb_decimal_calc_core_ip.v"]] "tb_decimal_calc_core_ip" $work_dir $xvlog_bin $xelab_bin $xsim_bin
run_tb "04_two_ip_system" [concat $ip1_files $ip2_files [list "$base_dir/sim/tb_two_ip_system.v"]] "tb_two_ip_system" $work_dir $xvlog_bin $xelab_bin $xsim_bin

cd $base_dir
puts "======================================================================"
puts "  ALL 4 TESTBENCH SUITES COMPLETED!"
puts "======================================================================"
exit 0
