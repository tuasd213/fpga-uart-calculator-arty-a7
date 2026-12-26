# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set Page_0 [ipgui::add_page $IPINST -name "Page 0"]
  set CLK_FREQ_HZ [ipgui::add_param $IPINST -name "CLK_FREQ_HZ" -parent ${Page_0}]
  set_property tooltip {Input clock frequency in Hz used to compute baud phase-accumulator increments} ${CLK_FREQ_HZ}
  set FIFO_AW [ipgui::add_param $IPINST -name "FIFO_AW" -parent ${Page_0}]
  set_property tooltip {Address width for both RX and TX LUTRAM FIFOs (default 4 -> 16 bytes)} ${FIFO_AW}
  set LED_STRETCH [ipgui::add_param $IPINST -name "LED_STRETCH" -parent ${Page_0}]
  set_property tooltip {Pulse stretch cycles for UART frame/overflow error LED} ${LED_STRETCH}


}

proc update_PARAM_VALUE.CLK_FREQ_HZ { PARAM_VALUE.CLK_FREQ_HZ } {
	# Procedure called to update CLK_FREQ_HZ when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.CLK_FREQ_HZ { PARAM_VALUE.CLK_FREQ_HZ } {
	# Procedure called to validate CLK_FREQ_HZ
	return true
}

proc update_PARAM_VALUE.FIFO_AW { PARAM_VALUE.FIFO_AW } {
	# Procedure called to update FIFO_AW when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.FIFO_AW { PARAM_VALUE.FIFO_AW } {
	# Procedure called to validate FIFO_AW
	return true
}

proc update_PARAM_VALUE.LED_STRETCH { PARAM_VALUE.LED_STRETCH } {
	# Procedure called to update LED_STRETCH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.LED_STRETCH { PARAM_VALUE.LED_STRETCH } {
	# Procedure called to validate LED_STRETCH
	return true
}


proc update_MODELPARAM_VALUE.CLK_FREQ_HZ { MODELPARAM_VALUE.CLK_FREQ_HZ PARAM_VALUE.CLK_FREQ_HZ } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.CLK_FREQ_HZ}] ${MODELPARAM_VALUE.CLK_FREQ_HZ}
}

proc update_MODELPARAM_VALUE.FIFO_AW { MODELPARAM_VALUE.FIFO_AW PARAM_VALUE.FIFO_AW } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.FIFO_AW}] ${MODELPARAM_VALUE.FIFO_AW}
}

proc update_MODELPARAM_VALUE.LED_STRETCH { MODELPARAM_VALUE.LED_STRETCH PARAM_VALUE.LED_STRETCH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.LED_STRETCH}] ${MODELPARAM_VALUE.LED_STRETCH}
}

