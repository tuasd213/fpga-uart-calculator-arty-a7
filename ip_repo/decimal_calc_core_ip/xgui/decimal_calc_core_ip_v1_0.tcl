# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set Page_0 [ipgui::add_page $IPINST -name "Page 0"]
  set DEC_CHAR [ipgui::add_param $IPINST -name "DEC_CHAR" -parent ${Page_0}]
  set_property tooltip {0x2E = '.' (dot), 0x2C = ',' (comma); can also be overridden dynamically via vio_dec_comma} ${DEC_CHAR}
  set LED_STRETCH [ipgui::add_param $IPINST -name "LED_STRETCH" -parent ${Page_0}]
  set_property tooltip {Pulse stretch cycles for busy activity LED} ${LED_STRETCH}


}

proc update_PARAM_VALUE.DEC_CHAR { PARAM_VALUE.DEC_CHAR } {
	# Procedure called to update DEC_CHAR when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.DEC_CHAR { PARAM_VALUE.DEC_CHAR } {
	# Procedure called to validate DEC_CHAR
	return true
}

proc update_PARAM_VALUE.LED_STRETCH { PARAM_VALUE.LED_STRETCH } {
	# Procedure called to update LED_STRETCH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.LED_STRETCH { PARAM_VALUE.LED_STRETCH } {
	# Procedure called to validate LED_STRETCH
	return true
}


proc update_MODELPARAM_VALUE.LED_STRETCH { MODELPARAM_VALUE.LED_STRETCH PARAM_VALUE.LED_STRETCH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.LED_STRETCH}] ${MODELPARAM_VALUE.LED_STRETCH}
}

proc update_MODELPARAM_VALUE.DEC_CHAR { MODELPARAM_VALUE.DEC_CHAR PARAM_VALUE.DEC_CHAR } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.DEC_CHAR}] ${MODELPARAM_VALUE.DEC_CHAR}
}

