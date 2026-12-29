set script_dir [file dirname [file normalize [info script]]]
set base_dir   [file normalize "$script_dir/.."]
set repo_dir   "$base_dir/ip_repo"
set tmp_dir    "$base_dir/build/_pkg_tmp"
set part_id    "xc7a35ticsg324-1L"

proc package_one_ip {ip_name display_name desc src_files top_mod root_dir tmp_proj_dir part_id param_setup_body} {
    puts "PACKAGING IP: $ip_name"
    file delete -force $tmp_proj_dir
    create_project -force ${ip_name}_pkg $tmp_proj_dir -part $part_id

    add_files -norecurse $src_files
    set_property top $top_mod [current_fileset]
    update_compile_order -fileset sources_1

    ipx::package_project -root_dir $root_dir \
        -vendor actvn.edu.vn \
        -library user \
        -name $ip_name \
        -taxonomy {/UserIP} \
        -force

    set core [ipx::current_core]
    set_property display_name $display_name $core
    set_property description  $desc $core
    set_property version      1.0 $core
    set_property vendor_display_name {ACTVN - FPGA Calculator} $core
    set_property supported_families {artix7 Production artix7l Production kintex7 Production spartan7 Production zynq Production} $core

    set rst_intf [ipx::get_bus_interfaces -of_objects $core rst]
    if {$rst_intf eq ""} {
        set rst_intf [ipx::infer_bus_interface rst xilinx.com:signal:reset_rtl:1.0 $core]
    }
    if {$rst_intf ne ""} {
        set pol [ipx::get_bus_parameters -of_objects $rst_intf POLARITY]
        if {$pol eq ""} {
            set pol [ipx::add_bus_parameter POLARITY $rst_intf]
        }
        set_property value ACTIVE_HIGH $pol
    }

    set clk_intf [ipx::get_bus_interfaces -of_objects $core clk]
    if {$clk_intf eq ""} {
        set clk_intf [ipx::infer_bus_interface clk xilinx.com:signal:clock_rtl:1.0 $core]
    }
    if {$clk_intf ne ""} {
        set arst [ipx::get_bus_parameters -of_objects $clk_intf ASSOCIATED_RESET]
        if {$arst eq ""} {
            set arst [ipx::add_bus_parameter ASSOCIATED_RESET $clk_intf]
        }
        set_property value rst $arst
    }

    eval $param_setup_body

    ipx::create_xgui_files $core
    ipx::update_checksums $core
    ipx::check_integrity $core
    ipx::save_core $core

    close_project
    file delete -force $tmp_proj_dir
    puts "DONE PACKAGING: $ip_name"
}

set ip1_dir "$repo_dir/uart_fifo_ip"
set ip1_srcs [list \
    "$ip1_dir/src/baud_gen.v" \
    "$ip1_dir/src/uart_rx.v" \
    "$ip1_dir/src/uart_tx.v" \
    "$ip1_dir/src/sync_fifo.v" \
    "$ip1_dir/src/uart_pulse_stretch.v" \
    "$ip1_dir/src/uart_fifo_ip.v" \
]
package_one_ip \
    "uart_fifo_ip" \
    "UART 8N1 + Dual Sync FIFO IP" \
    "UART 8N1 transceiver with 16x oversampling, phase-accumulator baud generator, RX/TX LUTRAM FIFOs, dynamic baud override, and debug ports." \
    $ip1_srcs \
    "uart_fifo_ip" \
    $ip1_dir \
    "$tmp_dir/uart_fifo_ip" \
    $part_id \
    {
        set p_clk [ipx::get_user_parameters CLK_FREQ_HZ -of_objects $core]
        if {$p_clk ne ""} {
            set_property display_name {System Clock Frequency (Hz)} $p_clk
            set_property value_validation_type range_long $p_clk
            set_property value_validation_range_minimum 20000000 $p_clk
            set_property value_validation_range_maximum 300000000 $p_clk
        }
        set g_clk [ipgui::get_guiparamspec -name CLK_FREQ_HZ -component $core]
        if {$g_clk ne ""} {
            set_property tooltip {Input clock frequency in Hz used to compute baud phase-accumulator increments} $g_clk
        }

        set p_aw [ipx::get_user_parameters FIFO_AW -of_objects $core]
        if {$p_aw ne ""} {
            set_property display_name {FIFO Address Width (Depth = 2^AW)} $p_aw
            set_property value_validation_type range_long $p_aw
            set_property value_validation_range_minimum 3 $p_aw
            set_property value_validation_range_maximum 8 $p_aw
        }
        set g_aw [ipgui::get_guiparamspec -name FIFO_AW -component $core]
        if {$g_aw ne ""} {
            set_property tooltip {Address width for both RX and TX LUTRAM FIFOs (default 4 -> 16 bytes)} $g_aw
        }

        set p_led [ipx::get_user_parameters LED_STRETCH -of_objects $core]
        if {$p_led ne ""} {
            set_property display_name {UART Error LED Stretch (Cycles)} $p_led
        }
        set g_led [ipgui::get_guiparamspec -name LED_STRETCH -component $core]
        if {$g_led ne ""} {
            set_property tooltip {Pulse stretch cycles for UART frame/overflow error LED} $g_led
        }
    }

set ip2_dir "$repo_dir/decimal_calc_core_ip"
set ip2_srcs [list \
    "$ip2_dir/src/calc_ctrl.v" \
    "$ip2_dir/src/expr_parser.v" \
    "$ip2_dir/src/alu.v" \
    "$ip2_dir/src/bin2bcd.v" \
    "$ip2_dir/src/resp_fmt.v" \
    "$ip2_dir/src/calc_pulse_stretch.v" \
    "$ip2_dir/src/decimal_calc_core_ip.v" \
]
package_one_ip \
    "decimal_calc_core_ip" \
    "Decimal Calculator Core IP (2-Digit Rounding)" \
    "Fixed-point decimal calculator core (+, -, *, /, %, 2-digit half-away-from-zero rounding, error detection) with FIFO interface, dynamic control, and debug probes." \
    $ip2_srcs \
    "decimal_calc_core_ip" \
    $ip2_dir \
    "$tmp_dir/decimal_calc_core_ip" \
    $part_id \
    {
        set p_led [ipx::get_user_parameters LED_STRETCH -of_objects $core]
        if {$p_led ne ""} {
            set_property display_name {Busy LED Stretch (Cycles)} $p_led
        }
        set g_led [ipgui::get_guiparamspec -name LED_STRETCH -component $core]
        if {$g_led ne ""} {
            set_property tooltip {Pulse stretch cycles for busy activity LED} $g_led
        }

        set p_dec [ipx::get_user_parameters DEC_CHAR -of_objects $core]
        if {$p_dec ne ""} {
            set_property display_name {Default Decimal Separator (ASCII)} $p_dec
        }
        set g_dec [ipgui::get_guiparamspec -name DEC_CHAR -component $core]
        if {$g_dec ne ""} {
            set_property tooltip {0x2E = '.' (dot), 0x2C = ',' (comma); can also be overridden dynamically via vio_dec_comma} $g_dec
        }
    }

file delete -force $tmp_dir
puts "ALL 2 CUSTOM IPS PACKAGED SUCCESSFULLY!"
exit 0
