# MGTREFCLK pins of xcku5p-ffvb676 (P side; N is implied)
set_property PACKAGE_PIN AB7 [get_ports {refclk_p[0]}] ;# MGTREFCLK0_224
set_property PACKAGE_PIN Y7  [get_ports {refclk_p[1]}] ;# MGTREFCLK1_224
set_property PACKAGE_PIN V7  [get_ports {refclk_p[2]}] ;# MGTREFCLK0_225
set_property PACKAGE_PIN T7  [get_ports {refclk_p[3]}] ;# MGTREFCLK1_225
set_property PACKAGE_PIN P7  [get_ports {refclk_p[4]}] ;# MGTREFCLK0_226
set_property PACKAGE_PIN M7  [get_ports {refclk_p[5]}] ;# MGTREFCLK1_226
set_property PACKAGE_PIN K7  [get_ports {refclk_p[6]}] ;# MGTREFCLK0_227
set_property PACKAGE_PIN H7  [get_ports {refclk_p[7]}] ;# MGTREFCLK1_227

create_clock -name refclk0 -period 2.8 [get_ports {refclk_p[0]}]
create_clock -name refclk1 -period 2.8 [get_ports {refclk_p[1]}]
create_clock -name refclk2 -period 2.8 [get_ports {refclk_p[2]}]
create_clock -name refclk3 -period 2.8 [get_ports {refclk_p[3]}]
create_clock -name refclk4 -period 2.8 [get_ports {refclk_p[4]}]
create_clock -name refclk5 -period 2.8 [get_ports {refclk_p[5]}]
create_clock -name refclk6 -period 2.8 [get_ports {refclk_p[6]}]
create_clock -name refclk7 -period 2.8 [get_ports {refclk_p[7]}]
create_clock -name tck -period 33.0 [get_pins u_bscan/TCK]
set_clock_groups -asynchronous -group tck -group refclk0 -group refclk1 -group refclk2 -group refclk3 \
    -group refclk4 -group refclk5 -group refclk6 -group refclk7

# Board: CFGBVS pin reads 0 -> bank 0 at 1.8 V; boots from SPI flash
set_property CFGBVS GND [current_design]
set_property CONFIG_VOLTAGE 1.8 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
