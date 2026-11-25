# Generates one GT Wizard instance per GTY quad (gt_q224 .. gt_q227), 4 lanes each,
# all fed from the single live refclk (MGTREFCLK0_225, 156.25 MHz).
# 25.78125G from 156.25 MHz needs QPLL0 N = 82.5 -> fractional-N numerator 2^23.
# Expects: $part, $build, $line_rate set by the caller.
set quads {224 {X0Y0 X0Y1 X0Y2 X0Y3} 225 {X0Y4 X0Y5 X0Y6 X0Y7} 226 {X0Y8 X0Y9 X0Y10 X0Y11} 227 {X0Y12 X0Y13 X0Y14 X0Y15}}
foreach {q chans} $quads {
    create_ip -vlnv xilinx.com:ip:gtwizard_ultrascale:1.7 -module_name gt_q$q -dir [file join $build ip]
    set gt [get_ips gt_q$q]
    set_property -dict [list \
        CONFIG.CHANNEL_ENABLE          $chans \
        CONFIG.TX_MASTER_CHANNEL       [lindex $chans 0] \
        CONFIG.RX_MASTER_CHANNEL       [lindex $chans 0] \
        CONFIG.TX_QPLL_FRACN_NUMERATOR [expr {$line_rate == 25.78125 ? 8388608 : 0}] \
        CONFIG.RX_QPLL_FRACN_NUMERATOR [expr {$line_rate == 25.78125 ? 8388608 : 0}] \
        CONFIG.TX_LINE_RATE            $line_rate \
        CONFIG.RX_LINE_RATE            $line_rate \
        CONFIG.TX_REFCLK_FREQUENCY     156.25 \
        CONFIG.RX_REFCLK_FREQUENCY     156.25 \
        CONFIG.TX_PLL_TYPE             QPLL0 \
        CONFIG.RX_PLL_TYPE             QPLL0 \
        CONFIG.TX_DATA_ENCODING        RAW \
        CONFIG.RX_DATA_DECODING        RAW \
        CONFIG.TX_USER_DATA_WIDTH      [expr {$line_rate > 16.375 ? 128 : 64}] \
        CONFIG.TX_INT_DATA_WIDTH       [expr {$line_rate > 16.375 ? 64 : 32}] \
        CONFIG.RX_USER_DATA_WIDTH      [expr {$line_rate > 16.375 ? 128 : 64}] \
        CONFIG.RX_INT_DATA_WIDTH       [expr {$line_rate > 16.375 ? 64 : 32}] \
        CONFIG.RX_COUPLING             AC \
        CONFIG.RX_EQ_MODE              AUTO \
        CONFIG.FREERUN_FREQUENCY       78.125 \
        CONFIG.LOCATE_TX_USER_CLOCKING CORE \
        CONFIG.LOCATE_RX_USER_CLOCKING CORE \
    ] $gt
    set_property CONFIG.ENABLE_OPTIONAL_PORTS \
        {txprbssel_in rxprbssel_in rxprbserr_out rxprbslocked_out rxprbscntreset_in txprbsforceerr_in
         rxpolarity_in txpolarity_in loopback_in rxcdrlock_out
         txdiffctrl_in txpostcursor_in txprecursor_in rxlpmen_in
         drpaddr_in drpclk_in drpdi_in drpen_in drpwe_in drpdo_out drprdy_out eyescanreset_in} $gt
    generate_target all $gt
}
