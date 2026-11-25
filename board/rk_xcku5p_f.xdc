# HamGeek RK-XCKU5P-F V1.2 (XCKU5P-2FFVB676I) - board pins recovered without a schematic.
# How each pin was found: see README.md ("Pin map") and fpga/pinprobe/.
# Rename the ports to match your top level and delete what you don't use.
#
# Bank voltages are inferred, not measured:
#   64, 65  1.2 V  (DDR4; the factory MIG runs DCI there)
#   66, 67  unknown (HP banks with VRP resistors fitted, most likely the FMC VADJ)
#   84, 86  3.3 V  (FT2232H UART, QSFP sideband, LEDs, keys)
#   87      unknown (all pins floating with nothing attached)

set_property CFGBVS GND [current_design]
set_property CONFIG_VOLTAGE 1.8 [current_design]
# Configuration: Master SPI (M[2:0] = 001). Flash part and bus width not identified yet.

# ---------------------------------------------------------------- clocks
# 200.000 MHz differential oscillator (factory MIG reference clock), bank 65
set_property PACKAGE_PIN T24 [get_ports sys_clk_p]
set_property PACKAGE_PIN U24 [get_ports sys_clk_n]
set_property IOSTANDARD DIFF_SSTL12 [get_ports {sys_clk_p sys_clk_n}]
create_clock -period 5.000 -name sys_clk [get_ports sys_clk_p]

# 156.25 MHz GTY reference clock, MGTREFCLK0_225 (QSFP28 quad). No IOSTANDARD for GT clocks.
set_property PACKAGE_PIN V7 [get_ports gt_refclk_p]
set_property PACKAGE_PIN V6 [get_ports gt_refclk_n]
create_clock -period 6.400 -name gt_refclk [get_ports gt_refclk_p]

# 2.5 MHz single-ended clock into K22 (bank 66, GC pin). Source unknown (could be an Ethernet PHY RX_CLK at 10 Mb/s).
# set_property -dict {PACKAGE_PIN K22 IOSTANDARD LVCMOS18} [get_ports clk_2m5]

# ---------------------------------------------------------------- UART (FT2232H channel B = /dev/ttyUSB1)
set_property -dict {PACKAGE_PIN AD13 IOSTANDARD LVCMOS33} [get_ports uart_rx]   ;# FPGA input  <- FTDI TXD
set_property -dict {PACKAGE_PIN AC14 IOSTANDARD LVCMOS33} [get_ports uart_tx]   ;# FPGA output -> FTDI RXD

# ---------------------------------------------------------------- LEDs (active high)
set_property -dict {PACKAGE_PIN H9  IOSTANDARD LVCMOS33} [get_ports {led[0]}]   ;# LED1
set_property -dict {PACKAGE_PIN J9  IOSTANDARD LVCMOS33} [get_ports {led[1]}]   ;# LED2
set_property -dict {PACKAGE_PIN G11 IOSTANDARD LVCMOS33} [get_ports {led[2]}]   ;# LED3
set_property -dict {PACKAGE_PIN H11 IOSTANDARD LVCMOS33} [get_ports {led[3]}]   ;# LED4

# ---------------------------------------------------------------- push buttons (active low, external pull-ups)
set_property -dict {PACKAGE_PIN K9  IOSTANDARD LVCMOS33} [get_ports {key_n[0]}] ;# KEY1
set_property -dict {PACKAGE_PIN K10 IOSTANDARD LVCMOS33} [get_ports {key_n[1]}] ;# KEY2
set_property -dict {PACKAGE_PIN J10 IOSTANDARD LVCMOS33} [get_ports {key_n[2]}] ;# KEY3
set_property -dict {PACKAGE_PIN J11 IOSTANDARD LVCMOS33} [get_ports {key_n[3]}] ;# KEY4

# ---------------------------------------------------------------- QSFP28 (GTY quad 225)
# Lanes: X0Y4..X0Y7 = QSFP lanes 0..3, straight through, no P/N inversion.
set_property PACKAGE_PIN AE15 [get_ports qsfp_scl]
set_property PACKAGE_PIN AE13 [get_ports qsfp_sda]
set_property PACKAGE_PIN AA13 [get_ports qsfp_modprs_n]      ;# low = module present
set_property IOSTANDARD LVCMOS33 [get_ports {qsfp_scl qsfp_sda qsfp_modprs_n}]
# W12 and W14 lose their pull-up when the module is removed, so they are two of
# ModSelL / ResetL / LPMode (module-side pull-ups). Which is which is not yet known.
# set_property -dict {PACKAGE_PIN W12 IOSTANDARD LVCMOS33} [get_ports qsfp_ctl_a]
# set_property -dict {PACKAGE_PIN W14 IOSTANDARD LVCMOS33} [get_ports qsfp_ctl_b]

# ---------------------------------------------------------------- DDR4 (factory MIG: 2400 MT/s, 32 bit, 1 rank)
# Data side, bank 64. Within a byte the DQ order is free for the MIG; byte groups, DQS and DM are fixed.
#   byte  DQS_t/DQS_c   DM_n/DBI_n   DQ (8 pins, any order)
#   T0    AC26/AD26     AE25         AB25 AB26 AF24 AF25 AD24 AD25 AB24 AC24
#   T1    AA22/AB22     AE22         AD23 AE23 AC22 AC23 AD21 AE21 AB21 AC21
#   T2    AC18/AD18     AD20         AC19 AD19 AF18 AF19 AE17 AF17 AD16 AE16
#   T3    AB17/AC17     Y20          AA19 AB19 AA20 AB20 Y17  AA17 Y18  AA18
# Address/command side, bank 65: CK_t/CK_c = V24/W24. The other 24 command/address/control outputs are
#   R22 Y22 R23 T25 P20 Y25 P21 Y26 R20 AA24 P24 R21 AA25 W25 U26 P23 W26 V26 V23 P25 W23 P26 R25 R26
# but their individual functions (A0..A16, BA, BG, ACT_n, CS_n, CKE, ODT) are NOT known, and RESET_n
# has not been located. A MIG cannot be generated from this alone.
