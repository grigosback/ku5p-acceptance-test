# HamGeek RK-XCKU5P-F V1.2 (XCKU5P-2FFVB676I) - board constraints.
#
# Source: the vendor pin-definition table and schematic, published at
# https://github.com/tommythorn/rk-xcku5p-f-v1.2 (doc/), generated from that table and cross-checked
# against the vendor DDR4 example XDC. Every pin also found independently by boundary scan
# (README.md, "Pin map") agrees with it.
#
# The everyday pins (clocks, UART, LEDs, keys, fan, QSFP sideband) are active; the peripherals are
# commented out. Uncomment what you use, rename the ports to match your top level.
#
# Bank voltages (schematic): 0 = 1.8 V, 64/65 = 1.2 V (DDR_1V2), 66/67 = VCC_ADJ1 = 1.8 V,
# 84/86/87 = 3.3 V. Configuration: MX25U51245G (512 Mbit, 1.8 V) in SPI x4, M[2:0] = 001.

set_property CFGBVS GND [current_design]
set_property CONFIG_VOLTAGE 1.8 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 51.0 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

# ---------------- clocks
# 200 MHz differential oscillator (SG3225VAN), bank 65 -- also the vendor MIG reference clock
set_property -dict {PACKAGE_PIN T24  IOSTANDARD DIFF_SSTL12} [get_ports {sys_clk_p}] ;# SYS_CLK_P
set_property -dict {PACKAGE_PIN U24  IOSTANDARD DIFF_SSTL12} [get_ports {sys_clk_n}] ;# SYS_CLK_N
create_clock -period 5.000 -name sys_clk [get_ports sys_clk_p]
# 156.25 MHz GTY reference clock (SiT9120), MGTREFCLK0_225 = QSFP28 quad. GT clocks take no IOSTANDARD.
set_property -dict {PACKAGE_PIN V7} [get_ports {gt_refclk_p}]                  ;# GT_CLK156P25_P
set_property -dict {PACKAGE_PIN V6} [get_ports {gt_refclk_n}]                  ;# GT_CLK156P25_N
create_clock -period 6.400 -name gt_refclk [get_ports gt_refclk_p]
# PL_CLK, 50 MHz single-ended in the vendor table, but no clock was seen on AC13 here (oscillator
# apparently not fitted; tommythorn reports the same on his board).
# set_property -dict {PACKAGE_PIN AC13 IOSTANDARD LVCMOS33} [get_ports {pl_clk50}] ;# PL_CLK

# ---------------- UART (FT2232H channel B = /dev/ttyUSB1)
set_property -dict {PACKAGE_PIN AD13 IOSTANDARD LVCMOS33} [get_ports {uart_rx}] ;# FPGA_UART_RX, FPGA input  <- FTDI TXD
set_property -dict {PACKAGE_PIN AC14 IOSTANDARD LVCMOS33} [get_ports {uart_tx}] ;# FPGA_UART_TX, FPGA output -> FTDI RXD

# ---------------- LEDs (active high) and push buttons (active low, external pull-ups)
set_property -dict {PACKAGE_PIN H9   IOSTANDARD LVCMOS33} [get_ports {led[0]}] ;# LED1
set_property -dict {PACKAGE_PIN J9   IOSTANDARD LVCMOS33} [get_ports {led[1]}] ;# LED2
set_property -dict {PACKAGE_PIN G11  IOSTANDARD LVCMOS33} [get_ports {led[2]}] ;# LED3
set_property -dict {PACKAGE_PIN H11  IOSTANDARD LVCMOS33} [get_ports {led[3]}] ;# LED4
set_property -dict {PACKAGE_PIN K9   IOSTANDARD LVCMOS33} [get_ports {key_n[0]}] ;# KEY1
set_property -dict {PACKAGE_PIN K10  IOSTANDARD LVCMOS33} [get_ports {key_n[1]}] ;# KEY2
set_property -dict {PACKAGE_PIN J10  IOSTANDARD LVCMOS33} [get_ports {key_n[2]}] ;# KEY3
set_property -dict {PACKAGE_PIN J11  IOSTANDARD LVCMOS33} [get_ports {key_n[3]}] ;# KEY4
set_property -dict {PACKAGE_PIN G9   IOSTANDARD LVCMOS33} [get_ports {fan}]    ;# FAN, fan header control

# ---------------- QSFP28 (GTY quad 225)
# Lanes: QSFP lane N = GTYE4_CHANNEL_X0Y(4+N) = MGTY*N_225, straight through, no P/N inversion.
#   QSFP1 RX Y2/Y1 TX AA5/AA4, QSFP2 RX V2/V1 TX W5/W4, QSFP3 RX T2/T1 TX U5/U4, QSFP4 RX P2/P1 TX R5/R4
set_property -dict {PACKAGE_PIN AE15 IOSTANDARD LVCMOS33} [get_ports {qsfp_scl}] ;# QSFP_SCL
set_property -dict {PACKAGE_PIN AE13 IOSTANDARD LVCMOS33} [get_ports {qsfp_sda}] ;# QSFP_SDA
set_property -dict {PACKAGE_PIN AA13 IOSTANDARD LVCMOS33} [get_ports {qsfp_modprs_n}] ;# QSFP_MODPRSL, low = module present
set_property -dict {PACKAGE_PIN Y13  IOSTANDARD LVCMOS33} [get_ports {qsfp_int_n}] ;# QSFP_INTL
set_property -dict {PACKAGE_PIN W13  IOSTANDARD LVCMOS33} [get_ports {qsfp_modsel_n}] ;# QSFP_MODSELL, drive low to talk I2C
set_property -dict {PACKAGE_PIN W12  IOSTANDARD LVCMOS33} [get_ports {qsfp_reset_n}] ;# QSFP_RESETL
set_property -dict {PACKAGE_PIN W14  IOSTANDARD LVCMOS33} [get_ports {qsfp_lpmode}] ;# QSFP_LPMODE

# ---------------- PCIe Gen3 x4 (x8-size edge connector, 4 lanes wired), GTY quad 224, PCIE40E4_X0Y0
# Select GTY_Quad_224 / PCIe block X0Y0 in the XDMA/PCIe IP; the IP places the lanes (the vendor XDMA
# example uses exactly that). Board routing: PCIe lane N = MGTY*(3-N)_224, i.e. lane 0 on channel 3.
# The 100 MHz refclk comes from the slot. PERST# reaches T19 through a 74LVC1T45 shifted to 1.2 V.
# set_property -dict {PACKAGE_PIN AB7} [get_ports {pcie_refclk_p}]               ;# PCIE_CLK_P
# set_property -dict {PACKAGE_PIN AB6} [get_ports {pcie_refclk_n}]               ;# PCIE_CLK_N
# create_clock -period 10.000 -name pcie_refclk [get_ports pcie_refclk_p]
# set_property -dict {PACKAGE_PIN T19  IOSTANDARD LVCMOS12} [get_ports {pcie_perst_n}] ;# PCIE_RESET_FPGA

# ---------------- DDR4: 2x MT40A512M16LY-075 (x16), 32 bit, 1 rank, 2 GB
# MIG settings from the vendor example: MT40A512M16LY-075, tCK 750 ps (2666 MT/s), 200 MHz input clock
# (sys_clk above), 32 bit, DM_NO_DBI, CL 19 / CWL 14. BG1 is not routed (only BG0). The factory image
# runs its MIG at 2400 MT/s. Data in bank 64, address/command in bank 65. The MIG sets the IOSTANDARDs.
# Port names are the MIG defaults (c0_ddr4_*). WE_B/CAS_B/RAS_B are adr[14]/[15]/[16].
# set_property -dict {PACKAGE_PIN P19} [get_ports {c0_ddr4_reset_n}]             ;# DDR4_RST
# set_property -dict {PACKAGE_PIN V24} [get_ports {c0_ddr4_ck_t[0]}]             ;# DDR4_CLK_P
# set_property -dict {PACKAGE_PIN W24} [get_ports {c0_ddr4_ck_c[0]}]             ;# DDR4_CLK_N
# set_property -dict {PACKAGE_PIN P20} [get_ports {c0_ddr4_cke[0]}]              ;# DDR4_CKE
# set_property -dict {PACKAGE_PIN P25} [get_ports {c0_ddr4_cs_n[0]}]             ;# DDR4_CS_B
# set_property -dict {PACKAGE_PIN R23} [get_ports {c0_ddr4_odt[0]}]              ;# DDR4_ODT
# set_property -dict {PACKAGE_PIN P24} [get_ports {c0_ddr4_act_n}]               ;# DDR4_ACT_B
# set_property -dict {PACKAGE_PIN R22} [get_ports {c0_ddr4_bg[0]}]               ;# DDR4_BG0
# set_property -dict {PACKAGE_PIN P21} [get_ports {c0_ddr4_ba[0]}]               ;# DDR4_BA0
# set_property -dict {PACKAGE_PIN P26} [get_ports {c0_ddr4_ba[1]}]               ;# DDR4_BA1
# set_property -dict {PACKAGE_PIN Y22} [get_ports {c0_ddr4_adr[0]}]              ;# DDR4_A0
# set_property -dict {PACKAGE_PIN Y25} [get_ports {c0_ddr4_adr[1]}]              ;# DDR4_A1
# set_property -dict {PACKAGE_PIN W23} [get_ports {c0_ddr4_adr[2]}]              ;# DDR4_A2
# set_property -dict {PACKAGE_PIN V26} [get_ports {c0_ddr4_adr[3]}]              ;# DDR4_A3
# set_property -dict {PACKAGE_PIN R26} [get_ports {c0_ddr4_adr[4]}]              ;# DDR4_A4
# set_property -dict {PACKAGE_PIN U26} [get_ports {c0_ddr4_adr[5]}]              ;# DDR4_A5
# set_property -dict {PACKAGE_PIN R21} [get_ports {c0_ddr4_adr[6]}]              ;# DDR4_A6
# set_property -dict {PACKAGE_PIN W25} [get_ports {c0_ddr4_adr[7]}]              ;# DDR4_A7
# set_property -dict {PACKAGE_PIN R20} [get_ports {c0_ddr4_adr[8]}]              ;# DDR4_A8
# set_property -dict {PACKAGE_PIN Y26} [get_ports {c0_ddr4_adr[9]}]              ;# DDR4_A9
# set_property -dict {PACKAGE_PIN R25} [get_ports {c0_ddr4_adr[10]}]             ;# DDR4_A10
# set_property -dict {PACKAGE_PIN V23} [get_ports {c0_ddr4_adr[11]}]             ;# DDR4_A11
# set_property -dict {PACKAGE_PIN AA24} [get_ports {c0_ddr4_adr[12]}]            ;# DDR4_A12
# set_property -dict {PACKAGE_PIN W26} [get_ports {c0_ddr4_adr[13]}]             ;# DDR4_A13
# set_property -dict {PACKAGE_PIN P23} [get_ports {c0_ddr4_adr[14]}]             ;# DDR4_WE_B
# set_property -dict {PACKAGE_PIN AA25} [get_ports {c0_ddr4_adr[15]}]            ;# DDR4_CAS_B
# set_property -dict {PACKAGE_PIN T25} [get_ports {c0_ddr4_adr[16]}]             ;# DDR4_RAS_B
# set_property -dict {PACKAGE_PIN AC26} [get_ports {c0_ddr4_dqs_t[0]}]           ;# DDR4_DQS0_P
# set_property -dict {PACKAGE_PIN AD26} [get_ports {c0_ddr4_dqs_c[0]}]           ;# DDR4_DQS0_N
# set_property -dict {PACKAGE_PIN AE25} [get_ports {c0_ddr4_dm_dbi_n[0]}]        ;# DDR4_DM0
# set_property -dict {PACKAGE_PIN AF24} [get_ports {c0_ddr4_dq[0]}]              ;# DDR4_DQ0
# set_property -dict {PACKAGE_PIN AF25} [get_ports {c0_ddr4_dq[1]}]              ;# DDR4_DQ1
# set_property -dict {PACKAGE_PIN AD24} [get_ports {c0_ddr4_dq[2]}]              ;# DDR4_DQ2
# set_property -dict {PACKAGE_PIN AB26} [get_ports {c0_ddr4_dq[3]}]              ;# DDR4_DQ3
# set_property -dict {PACKAGE_PIN AC24} [get_ports {c0_ddr4_dq[4]}]              ;# DDR4_DQ4
# set_property -dict {PACKAGE_PIN AB25} [get_ports {c0_ddr4_dq[5]}]              ;# DDR4_DQ5
# set_property -dict {PACKAGE_PIN AD25} [get_ports {c0_ddr4_dq[6]}]              ;# DDR4_DQ6
# set_property -dict {PACKAGE_PIN AB24} [get_ports {c0_ddr4_dq[7]}]              ;# DDR4_DQ7
# set_property -dict {PACKAGE_PIN AA22} [get_ports {c0_ddr4_dqs_t[1]}]           ;# DDR4_DQS1_P
# set_property -dict {PACKAGE_PIN AB22} [get_ports {c0_ddr4_dqs_c[1]}]           ;# DDR4_DQS1_N
# set_property -dict {PACKAGE_PIN AE22} [get_ports {c0_ddr4_dm_dbi_n[1]}]        ;# DDR4_DM1
# set_property -dict {PACKAGE_PIN AC21} [get_ports {c0_ddr4_dq[8]}]              ;# DDR4_DQ8
# set_property -dict {PACKAGE_PIN AD23} [get_ports {c0_ddr4_dq[9]}]              ;# DDR4_DQ9
# set_property -dict {PACKAGE_PIN AD21} [get_ports {c0_ddr4_dq[10]}]             ;# DDR4_DQ10
# set_property -dict {PACKAGE_PIN AC22} [get_ports {c0_ddr4_dq[11]}]             ;# DDR4_DQ11
# set_property -dict {PACKAGE_PIN AB21} [get_ports {c0_ddr4_dq[12]}]             ;# DDR4_DQ12
# set_property -dict {PACKAGE_PIN AE23} [get_ports {c0_ddr4_dq[13]}]             ;# DDR4_DQ13
# set_property -dict {PACKAGE_PIN AE21} [get_ports {c0_ddr4_dq[14]}]             ;# DDR4_DQ14
# set_property -dict {PACKAGE_PIN AC23} [get_ports {c0_ddr4_dq[15]}]             ;# DDR4_DQ15
# set_property -dict {PACKAGE_PIN AC18} [get_ports {c0_ddr4_dqs_t[2]}]           ;# DDR4_DQS2_P
# set_property -dict {PACKAGE_PIN AD18} [get_ports {c0_ddr4_dqs_c[2]}]           ;# DDR4_DQS2_N
# set_property -dict {PACKAGE_PIN AD20} [get_ports {c0_ddr4_dm_dbi_n[2]}]        ;# DDR4_DM2
# set_property -dict {PACKAGE_PIN AE16} [get_ports {c0_ddr4_dq[16]}]             ;# DDR4_DQ16
# set_property -dict {PACKAGE_PIN AD19} [get_ports {c0_ddr4_dq[17]}]             ;# DDR4_DQ17
# set_property -dict {PACKAGE_PIN AD16} [get_ports {c0_ddr4_dq[18]}]             ;# DDR4_DQ18
# set_property -dict {PACKAGE_PIN AF17} [get_ports {c0_ddr4_dq[19]}]             ;# DDR4_DQ19
# set_property -dict {PACKAGE_PIN AC19} [get_ports {c0_ddr4_dq[20]}]             ;# DDR4_DQ20
# set_property -dict {PACKAGE_PIN AF19} [get_ports {c0_ddr4_dq[21]}]             ;# DDR4_DQ21
# set_property -dict {PACKAGE_PIN AF18} [get_ports {c0_ddr4_dq[22]}]             ;# DDR4_DQ22
# set_property -dict {PACKAGE_PIN AE17} [get_ports {c0_ddr4_dq[23]}]             ;# DDR4_DQ23
# set_property -dict {PACKAGE_PIN AB17} [get_ports {c0_ddr4_dqs_t[3]}]           ;# DDR4_DQS3_P
# set_property -dict {PACKAGE_PIN AC17} [get_ports {c0_ddr4_dqs_c[3]}]           ;# DDR4_DQS3_N
# set_property -dict {PACKAGE_PIN Y20} [get_ports {c0_ddr4_dm_dbi_n[3]}]         ;# DDR4_DM3
# set_property -dict {PACKAGE_PIN AA20} [get_ports {c0_ddr4_dq[24]}]             ;# DDR4_DQ24
# set_property -dict {PACKAGE_PIN AA18} [get_ports {c0_ddr4_dq[25]}]             ;# DDR4_DQ25
# set_property -dict {PACKAGE_PIN AA19} [get_ports {c0_ddr4_dq[26]}]             ;# DDR4_DQ26
# set_property -dict {PACKAGE_PIN Y18} [get_ports {c0_ddr4_dq[27]}]              ;# DDR4_DQ27
# set_property -dict {PACKAGE_PIN AB20} [get_ports {c0_ddr4_dq[28]}]             ;# DDR4_DQ28
# set_property -dict {PACKAGE_PIN Y17} [get_ports {c0_ddr4_dq[29]}]              ;# DDR4_DQ29
# set_property -dict {PACKAGE_PIN AB19} [get_ports {c0_ddr4_dq[30]}]             ;# DDR4_DQ30
# set_property -dict {PACKAGE_PIN AA17} [get_ports {c0_ddr4_dq[31]}]             ;# DDR4_DQ31
# Not used by the MIG: DDR4_ALERT_B = U25 (pulled up), DDR4_PARITY = Y23 (pulled down)

# ---------------- Gigabit Ethernet: RTL8211F-CG, RGMII, bank 66 (1.8 V)
# K22 shows 2.5 MHz with no link (RXC at 10 Mb/s rate); K23/K25/K26/L24/L25 have strap pull-downs.
# set_property -dict {PACKAGE_PIN K22  IOSTANDARD LVCMOS18} [get_ports {eth_rxc}] ;# PHY1_RXCK
# set_property -dict {PACKAGE_PIN K23  IOSTANDARD LVCMOS18} [get_ports {eth_rx_ctl}] ;# PHY1_RXCTL
# set_property -dict {PACKAGE_PIN L24  IOSTANDARD LVCMOS18} [get_ports {eth_rxd[0]}] ;# PHY1_RXD0
# set_property -dict {PACKAGE_PIN L25  IOSTANDARD LVCMOS18} [get_ports {eth_rxd[1]}] ;# PHY1_RXD1
# set_property -dict {PACKAGE_PIN K25  IOSTANDARD LVCMOS18} [get_ports {eth_rxd[2]}] ;# PHY1_RXD2
# set_property -dict {PACKAGE_PIN K26  IOSTANDARD LVCMOS18} [get_ports {eth_rxd[3]}] ;# PHY1_RXD3
# set_property -dict {PACKAGE_PIN M25  IOSTANDARD LVCMOS18} [get_ports {eth_txc}] ;# PHY1_TXCK
# set_property -dict {PACKAGE_PIN M26  IOSTANDARD LVCMOS18} [get_ports {eth_tx_ctl}] ;# PHY1_TXCTL
# set_property -dict {PACKAGE_PIN L23  IOSTANDARD LVCMOS18} [get_ports {eth_txd[0]}] ;# PHY1_TXD0
# set_property -dict {PACKAGE_PIN L22  IOSTANDARD LVCMOS18} [get_ports {eth_txd[1]}] ;# PHY1_TXD1
# set_property -dict {PACKAGE_PIN L20  IOSTANDARD LVCMOS18} [get_ports {eth_txd[2]}] ;# PHY1_TXD2
# set_property -dict {PACKAGE_PIN K20  IOSTANDARD LVCMOS18} [get_ports {eth_txd[3]}] ;# PHY1_TXD3
# set_property -dict {PACKAGE_PIN L19  IOSTANDARD LVCMOS18} [get_ports {eth_mdc}] ;# PHY1_MDC
# set_property -dict {PACKAGE_PIN M19  IOSTANDARD LVCMOS18} [get_ports {eth_mdio}] ;# PHY1_MDIO

# ---------------- microSD (bank 84, 3.3 V; 10k pull-ups on CMD/D3, SD_CD pulled up = no card)
# set_property -dict {PACKAGE_PIN Y15  IOSTANDARD LVCMOS33} [get_ports {sd_clk}] ;# SD_CLK
# set_property -dict {PACKAGE_PIN AA15 IOSTANDARD LVCMOS33} [get_ports {sd_cmd}] ;# SD_CMD
# set_property -dict {PACKAGE_PIN Y16  IOSTANDARD LVCMOS33} [get_ports {sd_cd_n}] ;# SD_CD
# set_property -dict {PACKAGE_PIN AB14 IOSTANDARD LVCMOS33} [get_ports {sd_dat[0]}] ;# SD_D0
# set_property -dict {PACKAGE_PIN AA14 IOSTANDARD LVCMOS33} [get_ports {sd_dat[1]}] ;# SD_D1
# set_property -dict {PACKAGE_PIN AB16 IOSTANDARD LVCMOS33} [get_ports {sd_dat[2]}] ;# SD_D2
# set_property -dict {PACKAGE_PIN AB15 IOSTANDARD LVCMOS33} [get_ports {sd_dat[3]}] ;# SD_D3

# ---------------- MIPI CSI-2 camera connector
# D-PHY clock + 4 lanes on bank 65 (1.2 V, MIPI_DPHY_DCI); camera control on bank 66 (1.8 V).
# set_property -dict {PACKAGE_PIN U19  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_clk_p}] ;# MIPI_CLK_P
# set_property -dict {PACKAGE_PIN V19  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_clk_n}] ;# MIPI_CLK_N
# set_property -dict {PACKAGE_PIN T22  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_dp[0]}] ;# MIPI_LAN0_P
# set_property -dict {PACKAGE_PIN T23  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_dn[0]}] ;# MIPI_LAN0_N
# set_property -dict {PACKAGE_PIN U21  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_dp[1]}] ;# MIPI_LAN1_P
# set_property -dict {PACKAGE_PIN U22  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_dn[1]}] ;# MIPI_LAN1_N
# set_property -dict {PACKAGE_PIN T20  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_dp[2]}] ;# MIPI_LAN2_P
# set_property -dict {PACKAGE_PIN U20  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_dn[2]}] ;# MIPI_LAN2_N
# set_property -dict {PACKAGE_PIN V21  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_dp[3]}] ;# MIPI_LAN3_P
# set_property -dict {PACKAGE_PIN V22  IOSTANDARD MIPI_DPHY_DCI} [get_ports {mipi_dn[3]}] ;# MIPI_LAN3_N
# set_property -dict {PACKAGE_PIN K21  IOSTANDARD LVCMOS18} [get_ports {cam_clk}] ;# CAM_CLK
# set_property -dict {PACKAGE_PIN J21  IOSTANDARD LVCMOS18} [get_ports {cam_rst}] ;# CAM_RST
# set_property -dict {PACKAGE_PIN M21  IOSTANDARD LVCMOS18} [get_ports {cam_pwdn}] ;# CAM_PWDN
# set_property -dict {PACKAGE_PIN J25  IOSTANDARD LVCMOS18} [get_ports {cam_scl}] ;# CAM_SCL
# set_property -dict {PACKAGE_PIN J26  IOSTANDARD LVCMOS18} [get_ports {cam_sda}] ;# CAM_SDA

# ---------------- 40-pin header: IO1..IO17 as P/N pairs = hdr_p/hdr_n[0..16], banks 86/87 (3.3 V, HD banks: no LVDS outputs)
# set_property -dict {PACKAGE_PIN D11  IOSTANDARD LVCMOS33} [get_ports {hdr_p[0]}] ;# IO1_P
# set_property -dict {PACKAGE_PIN D10  IOSTANDARD LVCMOS33} [get_ports {hdr_n[0]}] ;# IO1_N
# set_property -dict {PACKAGE_PIN E11  IOSTANDARD LVCMOS33} [get_ports {hdr_p[1]}] ;# IO2_P
# set_property -dict {PACKAGE_PIN E10  IOSTANDARD LVCMOS33} [get_ports {hdr_n[1]}] ;# IO2_N
# set_property -dict {PACKAGE_PIN C11  IOSTANDARD LVCMOS33} [get_ports {hdr_p[2]}] ;# IO3_P
# set_property -dict {PACKAGE_PIN B11  IOSTANDARD LVCMOS33} [get_ports {hdr_n[2]}] ;# IO3_N
# set_property -dict {PACKAGE_PIN D9   IOSTANDARD LVCMOS33} [get_ports {hdr_p[3]}] ;# IO4_P
# set_property -dict {PACKAGE_PIN C9   IOSTANDARD LVCMOS33} [get_ports {hdr_n[3]}] ;# IO4_N
# set_property -dict {PACKAGE_PIN B9   IOSTANDARD LVCMOS33} [get_ports {hdr_p[4]}] ;# IO5_P
# set_property -dict {PACKAGE_PIN A9   IOSTANDARD LVCMOS33} [get_ports {hdr_n[4]}] ;# IO5_N
# set_property -dict {PACKAGE_PIN B10  IOSTANDARD LVCMOS33} [get_ports {hdr_p[5]}] ;# IO6_P
# set_property -dict {PACKAGE_PIN A10  IOSTANDARD LVCMOS33} [get_ports {hdr_n[5]}] ;# IO6_N
# set_property -dict {PACKAGE_PIN A13  IOSTANDARD LVCMOS33} [get_ports {hdr_p[6]}] ;# IO7_P
# set_property -dict {PACKAGE_PIN A12  IOSTANDARD LVCMOS33} [get_ports {hdr_n[6]}] ;# IO7_N
# set_property -dict {PACKAGE_PIN B14  IOSTANDARD LVCMOS33} [get_ports {hdr_p[7]}] ;# IO8_P
# set_property -dict {PACKAGE_PIN A14  IOSTANDARD LVCMOS33} [get_ports {hdr_n[7]}] ;# IO8_N
# set_property -dict {PACKAGE_PIN C14  IOSTANDARD LVCMOS33} [get_ports {hdr_p[8]}] ;# IO9_P
# set_property -dict {PACKAGE_PIN C13  IOSTANDARD LVCMOS33} [get_ports {hdr_n[8]}] ;# IO9_N
# set_property -dict {PACKAGE_PIN C12  IOSTANDARD LVCMOS33} [get_ports {hdr_p[9]}] ;# IO10_P
# set_property -dict {PACKAGE_PIN B12  IOSTANDARD LVCMOS33} [get_ports {hdr_n[9]}] ;# IO10_N
# set_property -dict {PACKAGE_PIN D14  IOSTANDARD LVCMOS33} [get_ports {hdr_p[10]}] ;# IO11_P
# set_property -dict {PACKAGE_PIN D13  IOSTANDARD LVCMOS33} [get_ports {hdr_n[10]}] ;# IO11_N
# set_property -dict {PACKAGE_PIN E13  IOSTANDARD LVCMOS33} [get_ports {hdr_p[11]}] ;# IO12_P
# set_property -dict {PACKAGE_PIN E12  IOSTANDARD LVCMOS33} [get_ports {hdr_n[11]}] ;# IO12_N
# set_property -dict {PACKAGE_PIN F14  IOSTANDARD LVCMOS33} [get_ports {hdr_p[12]}] ;# IO13_P
# set_property -dict {PACKAGE_PIN F13  IOSTANDARD LVCMOS33} [get_ports {hdr_n[12]}] ;# IO13_N
# set_property -dict {PACKAGE_PIN G12  IOSTANDARD LVCMOS33} [get_ports {hdr_p[13]}] ;# IO14_P
# set_property -dict {PACKAGE_PIN F12  IOSTANDARD LVCMOS33} [get_ports {hdr_n[13]}] ;# IO14_N
# set_property -dict {PACKAGE_PIN H14  IOSTANDARD LVCMOS33} [get_ports {hdr_p[14]}] ;# IO15_P
# set_property -dict {PACKAGE_PIN G14  IOSTANDARD LVCMOS33} [get_ports {hdr_n[14]}] ;# IO15_N
# set_property -dict {PACKAGE_PIN J15  IOSTANDARD LVCMOS33} [get_ports {hdr_p[15]}] ;# IO16_P
# set_property -dict {PACKAGE_PIN J14  IOSTANDARD LVCMOS33} [get_ports {hdr_n[15]}] ;# IO16_N
# set_property -dict {PACKAGE_PIN J13  IOSTANDARD LVCMOS33} [get_ports {hdr_p[16]}] ;# IO17_P
# set_property -dict {PACKAGE_PIN H13  IOSTANDARD LVCMOS33} [get_ports {hdr_n[16]}] ;# IO17_N

# ---------------- FMC HPC: LA00..LA33, CLK0/1 on banks 66/67 (VADJ = 1.8 V fixed), 8 GTY lanes on quads 226/227
# VADJ comes from a TLV62130 set to 1.8 V by R129/RA1 (2.49k/2k); change RA1 for another VADJ.
# HA/HB banks are not connected. DP0..3 = MGTY*0..3_226, DP4..7 = MGTY*0..3_227 (lane N = channel N).
#   GBTCLK0_M2C = MGTREFCLK0_226 (P7/P6), GBTCLK1_M2C = MGTREFCLK0_227 (K7/K6).
# set_property -dict {PACKAGE_PIN F10  IOSTANDARD LVCMOS33} [get_ports {fmc_scl}] ;# FMC_SCL
# set_property -dict {PACKAGE_PIN F9   IOSTANDARD LVCMOS33} [get_ports {fmc_sda}] ;# FMC_SDA
# set_property -dict {PACKAGE_PIN G10  IOSTANDARD LVCMOS33} [get_ports {fmc_pg_c2m}] ;# PWRGD, pulled up
# set_property -dict {PACKAGE_PIN H23  IOSTANDARD LVCMOS18} [get_ports {fmc_clk0_m2c_p}] ;# FMC_CLK0_P
# set_property -dict {PACKAGE_PIN H24  IOSTANDARD LVCMOS18} [get_ports {fmc_clk0_m2c_n}] ;# FMC_CLK0_N
# set_property -dict {PACKAGE_PIN B19  IOSTANDARD LVCMOS18} [get_ports {fmc_clk1_m2c_p}] ;# FMC_CLK1_P
# set_property -dict {PACKAGE_PIN B20  IOSTANDARD LVCMOS18} [get_ports {fmc_clk1_m2c_n}] ;# FMC_CLK1_N
# set_property -dict {PACKAGE_PIN G24  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[0]}] ;# FMC_LA00_CC_P
# set_property -dict {PACKAGE_PIN G25  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[0]}] ;# FMC_LA00_CC_N
# set_property -dict {PACKAGE_PIN J23  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[1]}] ;# FMC_LA01_CC_P
# set_property -dict {PACKAGE_PIN J24  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[1]}] ;# FMC_LA01_CC_N
# set_property -dict {PACKAGE_PIN H21  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[2]}] ;# FMC_LA02_P
# set_property -dict {PACKAGE_PIN H22  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[2]}] ;# FMC_LA02_N
# set_property -dict {PACKAGE_PIN J19  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[3]}] ;# FMC_LA03_P
# set_property -dict {PACKAGE_PIN J20  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[3]}] ;# FMC_LA03_N
# set_property -dict {PACKAGE_PIN H26  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[4]}] ;# FMC_LA04_P
# set_property -dict {PACKAGE_PIN G26  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[4]}] ;# FMC_LA04_N
# set_property -dict {PACKAGE_PIN F24  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[5]}] ;# FMC_LA05_P
# set_property -dict {PACKAGE_PIN F25  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[5]}] ;# FMC_LA05_N
# set_property -dict {PACKAGE_PIN G20  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[6]}] ;# FMC_LA06_P
# set_property -dict {PACKAGE_PIN G21  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[6]}] ;# FMC_LA06_N
# set_property -dict {PACKAGE_PIN D24  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[7]}] ;# FMC_LA07_P
# set_property -dict {PACKAGE_PIN D25  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[7]}] ;# FMC_LA07_N
# set_property -dict {PACKAGE_PIN D26  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[8]}] ;# FMC_LA08_P
# set_property -dict {PACKAGE_PIN C26  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[8]}] ;# FMC_LA08_N
# set_property -dict {PACKAGE_PIN E25  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[9]}] ;# FMC_LA09_P
# set_property -dict {PACKAGE_PIN E26  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[9]}] ;# FMC_LA09_N
# set_property -dict {PACKAGE_PIN B25  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[10]}] ;# FMC_LA10_P
# set_property -dict {PACKAGE_PIN B26  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[10]}] ;# FMC_LA10_N
# set_property -dict {PACKAGE_PIN A24  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[11]}] ;# FMC_LA11_P
# set_property -dict {PACKAGE_PIN A25  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[11]}] ;# FMC_LA11_N
# set_property -dict {PACKAGE_PIN D23  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[12]}] ;# FMC_LA12_P
# set_property -dict {PACKAGE_PIN C24  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[12]}] ;# FMC_LA12_N
# set_property -dict {PACKAGE_PIN F23  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[13]}] ;# FMC_LA13_P
# set_property -dict {PACKAGE_PIN E23  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[13]}] ;# FMC_LA13_N
# set_property -dict {PACKAGE_PIN C23  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[14]}] ;# FMC_LA14_P
# set_property -dict {PACKAGE_PIN B24  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[14]}] ;# FMC_LA14_N
# set_property -dict {PACKAGE_PIN H18  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[15]}] ;# FMC_LA15_P
# set_property -dict {PACKAGE_PIN H19  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[15]}] ;# FMC_LA15_N
# set_property -dict {PACKAGE_PIN E21  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[16]}] ;# FMC_LA16_P
# set_property -dict {PACKAGE_PIN D21  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[16]}] ;# FMC_LA16_N
# set_property -dict {PACKAGE_PIN C18  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[17]}] ;# FMC_LA17_CC_P
# set_property -dict {PACKAGE_PIN C19  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[17]}] ;# FMC_LA17_CC_N
# set_property -dict {PACKAGE_PIN D19  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[18]}] ;# FMC_LA18_CC_P
# set_property -dict {PACKAGE_PIN D20  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[18]}] ;# FMC_LA18_CC_N
# set_property -dict {PACKAGE_PIN A22  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[19]}] ;# FMC_LA19_P
# set_property -dict {PACKAGE_PIN A23  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[19]}] ;# FMC_LA19_N
# set_property -dict {PACKAGE_PIN F20  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[20]}] ;# FMC_LA20_P
# set_property -dict {PACKAGE_PIN E20  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[20]}] ;# FMC_LA20_N
# set_property -dict {PACKAGE_PIN C21  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[21]}] ;# FMC_LA21_P
# set_property -dict {PACKAGE_PIN B21  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[21]}] ;# FMC_LA21_N
# set_property -dict {PACKAGE_PIN H16  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[22]}] ;# FMC_LA22_P
# set_property -dict {PACKAGE_PIN G16  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[22]}] ;# FMC_LA22_N
# set_property -dict {PACKAGE_PIN C22  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[23]}] ;# FMC_LA23_P
# set_property -dict {PACKAGE_PIN B22  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[23]}] ;# FMC_LA23_N
# set_property -dict {PACKAGE_PIN A17  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[24]}] ;# FMC_LA24_P
# set_property -dict {PACKAGE_PIN A18  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[24]}] ;# FMC_LA24_N
# set_property -dict {PACKAGE_PIN E18  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[25]}] ;# FMC_LA25_P
# set_property -dict {PACKAGE_PIN D18  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[25]}] ;# FMC_LA25_N
# set_property -dict {PACKAGE_PIN A19  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[26]}] ;# FMC_LA26_P
# set_property -dict {PACKAGE_PIN A20  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[26]}] ;# FMC_LA26_N
# set_property -dict {PACKAGE_PIN F18  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[27]}] ;# FMC_LA27_P
# set_property -dict {PACKAGE_PIN F19  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[27]}] ;# FMC_LA27_N
# set_property -dict {PACKAGE_PIN C17  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[28]}] ;# FMC_LA28_P
# set_property -dict {PACKAGE_PIN B17  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[28]}] ;# FMC_LA28_N
# set_property -dict {PACKAGE_PIN E16  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[29]}] ;# FMC_LA29_P
# set_property -dict {PACKAGE_PIN E17  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[29]}] ;# FMC_LA29_N
# set_property -dict {PACKAGE_PIN D16  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[30]}] ;# FMC_LA30_P
# set_property -dict {PACKAGE_PIN C16  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[30]}] ;# FMC_LA30_N
# set_property -dict {PACKAGE_PIN G15  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[31]}] ;# FMC_LA31_P
# set_property -dict {PACKAGE_PIN F15  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[31]}] ;# FMC_LA31_N
# set_property -dict {PACKAGE_PIN B15  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[32]}] ;# FMC_LA32_P
# set_property -dict {PACKAGE_PIN A15  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[32]}] ;# FMC_LA32_N
# set_property -dict {PACKAGE_PIN E15  IOSTANDARD LVCMOS18} [get_ports {fmc_la_p[33]}] ;# FMC_LA33_P
# set_property -dict {PACKAGE_PIN D15  IOSTANDARD LVCMOS18} [get_ports {fmc_la_n[33]}] ;# FMC_LA33_N
