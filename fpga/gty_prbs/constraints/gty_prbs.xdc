# HamGeek RK-XCKU5P-F, all-lane GTY PRBS tester.
# The GT Wizard XDCs LOC each channel (X0Y0..X0Y15), which fixes the GTY pins.

# MGTREFCLK0_225: 156.25 MHz (measured; only live GTY refclk on the bare board)
set_property PACKAGE_PIN V7 [get_ports refclk_p]
create_clock -period 6.400 -name refclk [get_ports refclk_p]

create_clock -period 33.000 -name tck [get_pins u_bscan/TCK]
set_clock_groups -asynchronous -group [get_clocks tck] -group [get_clocks -include_generated_clocks refclk]

# CDC: every crossing goes through cdc_sync (first stage "meta") or reads
# snapshot registers that are static by the time they are sampled.
set_false_path -to [get_cells -hierarchical -filter {NAME =~ *u_sync_*/meta_reg*}]
set_false_path -from [get_cells -hierarchical -filter {NAME =~ *snap_*_reg*}]
set_false_path -from [get_cells -hierarchical -filter {NAME =~ *injected_reg*}] -to [get_cells -hierarchical -filter {NAME =~ *snap_injected_reg*}]

# Board: CFGBVS reads 0 -> bank 0 at 1.8 V
set_property CFGBVS GND [current_design]
set_property CONFIG_VOLTAGE 1.8 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
