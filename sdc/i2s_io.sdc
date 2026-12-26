# Project      : APB I2S IP
# Date         : 2026-12-26
# Description  : Interface constraints of m_vlsit_apb_i2s_top (section 17 of the specification).
#                Read i2s_clocks.sdc first. Times are in ns.
#
# Set a variable before this file is read to change its default:
#   I2S_APB_IO_FRAC   part of the APB period used outside the IP; default 0.5
#   I2S_MCLK_IO_FRAC  part of the master clock period used outside the IP; default 0.5
# The pad and board delays of the serial pins are values of the SoC (TBD-003).

if {![info exists I2S_APB_IO_FRAC]}  { set I2S_APB_IO_FRAC 0.5 }
if {![info exists I2S_MCLK_IO_FRAC]} { set I2S_MCLK_IO_FRAC 0.5 }

# APB, DMA and interrupt ports
set i2s_apb_in  [get_ports {i_apb_psel i_apb_penable i_apb_pwrite i_apb_paddr[*] i_apb_pwdata[*] i_apb_pstrb[*] i_apb_pprot[*] i_dma_tx_ack i_dma_rx_ack}]
set i2s_apb_out [get_ports {o_apb_pready o_apb_pslverr o_apb_prdata[*] o_dma_tx_req o_dma_tx_single o_dma_rx_req o_dma_rx_single o_int_i2s o_int_i2s_tx o_int_i2s_rx}]
set_input_delay  [expr {$I2S_APB_IO_FRAC * $I2S_APB_PERIOD}] -clock CLK_APB $i2s_apb_in
set_output_delay [expr {$I2S_APB_IO_FRAC * $I2S_APB_PERIOD}] -clock CLK_APB $i2s_apb_out

# Serial outputs
set i2s_ser_out [get_ports {o_bclk_tx o_bclk_tx_oe o_ws_tx o_ws_tx_oe o_sdo_0 o_sdo_1 o_sdo_2 o_sdo_3 o_sdo_oe o_bclk_rx o_bclk_rx_oe o_ws_rx o_ws_rx_oe}]
set_output_delay [expr {$I2S_MCLK_IO_FRAC * $I2S_MCLK_PERIOD}] -clock CLK_MCLK $i2s_ser_out

# Static inputs (EXC-004) and asynchronous serial inputs that end at synchronizers (EXC-005)
set_false_path -from [get_ports {i_protect_en i_slverr_en}]
set_false_path -from [get_ports {i_bclk_tx i_ws_tx i_bclk_rx i_ws_rx i_sdi_0 i_sdi_1 i_sdi_2 i_sdi_3}]

# Reset pins: they assert asynchronously and the IP synchronizes the release. In scan mode the pins
# drive the flops directly, so recovery and removal are checked in the scan mode constraints.
set_false_path -from [get_ports {i_rst_n_apb i_rst_n_mclk}]
