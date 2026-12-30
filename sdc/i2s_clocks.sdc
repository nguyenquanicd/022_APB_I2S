# Project      : APB I2S IP
# Date         : 2026-12-30
# Description  : Clock constraints of m_vlsit_apb_i2s_top (section 17 of the specification).
#                Read this file first, then i2s_io.sdc. Times are in ns.
#
# Set a variable before this file is read to change its default:
#   I2S_APB_PERIOD   period of i_clk_apb;  default 1.667 (600 MHz target, DEC-034)
#   I2S_MCLK_PERIOD  period of i_clk_mclk; default 10.0 (100 MHz)
#   I2S_APB_UNCERT   setup uncertainty of i_clk_apb;  default 10 % of its period (DEC-037)
#   I2S_MCLK_UNCERT  setup uncertainty of i_clk_mclk; default 10 % of its period (DEC-037)
#   I2S_CLK_UNCERT   when set, one uncertainty for both clocks. The SoC sets the real values.
#   I2S_CDC_MAX      longest delay of a path between the two clocks; default: the shorter period

if {![info exists I2S_APB_PERIOD]}  { set I2S_APB_PERIOD 1.667 }
if {![info exists I2S_MCLK_PERIOD]} { set I2S_MCLK_PERIOD 10.0 }
if {[info exists I2S_CLK_UNCERT]} {
  set I2S_APB_UNCERT  $I2S_CLK_UNCERT
  set I2S_MCLK_UNCERT $I2S_CLK_UNCERT
}
if {![info exists I2S_APB_UNCERT]}  { set I2S_APB_UNCERT  [expr {0.1 * $I2S_APB_PERIOD}] }
if {![info exists I2S_MCLK_UNCERT]} { set I2S_MCLK_UNCERT [expr {0.1 * $I2S_MCLK_PERIOD}] }
if {![info exists I2S_CDC_MAX]} {
  if {$I2S_APB_PERIOD < $I2S_MCLK_PERIOD} {
    set I2S_CDC_MAX $I2S_APB_PERIOD
  } else {
    set I2S_CDC_MAX $I2S_MCLK_PERIOD
  }
}

create_clock -name CLK_APB  -period $I2S_APB_PERIOD  [get_ports i_clk_apb]
create_clock -name CLK_MCLK -period $I2S_MCLK_PERIOD [get_ports i_clk_mclk]
set_clock_uncertainty -setup $I2S_APB_UNCERT  [get_clocks CLK_APB]
set_clock_uncertainty -setup $I2S_MCLK_UNCERT [get_clocks CLK_MCLK]

# Clock crossings (EXC-001 to EXC-003). The clocks are asynchronous, but the Gray counts and the
# buses that a handshake qualifies need a delay limit. Do not add set_clock_groups or a false path
# between the clocks: both would remove the limit.
set_max_delay -ignore_clock_latency $I2S_CDC_MAX -from [get_clocks CLK_APB]  -to [get_clocks CLK_MCLK]
set_max_delay -ignore_clock_latency $I2S_CDC_MAX -from [get_clocks CLK_MCLK] -to [get_clocks CLK_APB]
set_false_path -hold -from [get_clocks CLK_APB]  -to [get_clocks CLK_MCLK]
set_false_path -hold -from [get_clocks CLK_MCLK] -to [get_clocks CLK_APB]

# Function mode. For the scan modes use the test clocks and set i_dft_scan_mode to 1 instead.
set_case_analysis 0 [get_ports i_dft_scan_mode]
