# HamGeek RK-XCKU5P-F acceptance test

Arrival test for the AliExpress HamGeek KU5P board (XCKU5P-2FFVB676I, QSFP28, PCIe x4,
FMC, 2 GB DDR4, onboard FT2232H JTAG/UART). The seller supplied no schematic or pin list,
so the board pins were first recovered by measurement (see "Pin map"): boundary-scan SAMPLE
of the factory image, the factory MIG's debug core, and a probe design that pulls, drives and
listens on every unknown pin. Control and readout go over JTAG through a BSCANE2 user
register. Free Vivado tier (2026.1 BASIC): no IBERT/ILA/VIO.

Later the vendor's own collateral for this board turned up, published by Tommy Thorn at
[tommythorn/rk-xcku5p-f-v1.2](https://github.com/tommythorn/rk-xcku5p-f-v1.2): schematic,
pin-definition table, user manual and example projects (DDR4, PCIe XDMA, RGMII, SD, UART).
Every pin found by measurement agrees with it. [`board/rk_xcku5p_f.xdc`](board/rk_xcku5p_f.xdc)
is now generated from the vendor pin table and covers the whole board, including DDR4, PCIe,
Ethernet, SD, MIPI, the 40-pin header and the FMC.

JTAG programming is volatile: a power cycle restores the factory flash image.

## Board facts found so far

| What | Value |
|---|---|
| JTAG | FT2232H `0403:6010` ("Xilinx" / "my product desc", serial 0ABC01), works with hw_server out of the box; channel B = `/dev/ttyUSB1` |
| Device | IDCODE 0x04A62093 (xcku5p), DNA `400200000170CFC014112245`, no eFuses blown |
| Config | Master SPI (M[2:0]=001), CFGBVS=0 -> bank 0 at 1.8 V; flash MX25U51245G (512 Mbit, 1.8 V), SPI x4 (schematic) |
| Power | 12 V from the DC jack or from the PCIe slot's 12 V pins, OR-ed through Schottky diodes; in a slot the board needs nothing else (USB-C only for JTAG/UART) |
| Bank voltages | 64/65 1.2 V (DDR4), 66/67 VCC_ADJ1 = 1.8 V fixed (FMC VADJ, set by a resistor divider), 84/86/87 3.3 V (schematic) |
| Factory image | MicroBlaze (64 KB LMB BRAM) + AXI GPIO + AXI IIC running a camera-sensor init table to I2C address 0x1A ("sensor_init Failed"), plus a standalone DDR4 MIG that is not on the CPU bus. A leftover demo, not a board test |
| Rails (idle) | VCCINT 0.853 V, VCCAUX 1.778 V, VCCBRAM 0.853 V, 36 °C |
| GTY refclks | Only **MGTREFCLK0_225 (V7/V6) = 156.25 MHz** live without PCIe/FMC attached; 224/226/227 refclks idle |
| QSFP28 | **Quad 225, GTYE4_CHANNEL_X0Y4..X0Y7**, lane N TX -> lane N RX through the loopback, no P/N inversion |
| Other quads | 224 = PCIe x4 (lane N on channel 3-N, refclk from the slot on MGTREFCLK0_224), 226/227 = FMC DP0..7 -- not looped back externally |
| Hard IP | 1x PCIE40E4 (X3Y0), 1x CMACE4 100G Ethernet MAC/PCS+RS-FEC (X3Y3, next to quad 227; the QSFP is on 225) |
| DDR4 | 2x MT40A512M16LY-075 (x16), 32 bit, one rank, data in bank 64, address/command in bank 65, BG1 not routed; the factory MIG runs 2400 MT/s and passes every calibration stage; the vendor example MIG is set for 2666 MT/s |

## Requirements and quick start

- Vivado/Vitis 2026.1 (free BASIC tier is enough; Kintex UltraScale+ device support installed).
  Scripts assume `/opt/Xilinx/2026.1`; the BSDL file is found through `$XILINX_VIVADO`/`$XILINX_VITIS`
  or `$KU5P_BSDL`.
- Linux with the Xilinx FTDI udev rules, the board on USB-C and 12 V.
- For the GTY tests, a QSFP28 loopback module (FS QSFP-LOOP-100G here).

```sh
# GTY PRBS31, 4 QSFP lanes at 25.78125G for 60 s, LPM equaliser
cd fpga/gty_prbs && vivado -mode batch -source build.tcl -tclargs 25.78125
xsdb gty.tcl program out/gty_prbs_25p78125.bit
xsdb gty.tcl test 60 25.78125 0 0x18 0 0 1

# Pin probe: pull test, clocks, LED blink, UART beacon, QSFP EEPROM
cd fpga/pinprobe && vivado -mode batch -source build.tcl -tclargs pulldown
xsdb pinprobe.tcl program out/pinprobe_pulldown.bit
xsdb pinprobe.tcl clocks 5
xsdb pinprobe.tcl drive blink H9 J9 G11 H11
xsdb pinprobe.tcl i2cread AE15 AE13 - 0x50 128 128
xsdb pinprobe.tcl reboot          # back to the factory image
```

Run `hw_server` first if xsdb does not start one itself. JTAG programming is volatile.

## Pin map

What measurement found, before the vendor documents were available. The vendor pin table
confirms every row; the last column says what it added. The full map is in the XDC.

| Function | Pins | Notes |
|---|---|---|
| 200 MHz system clock | T24 (P) / U24 (N), bank 65 | measured 200.0004 MHz against the 156.25 MHz GTY refclk; DIFF_SSTL12 |
| GTY refclk | V7/V6 = MGTREFCLK0_225 | 156.25 MHz |
| 2.5 MHz clock in | K22 (bank 66, GC) | guessed to be a 10 Mb/s MII/RGMII clock; vendor: RXC of the RTL8211F Ethernet PHY |
| UART (FT2232H ch. B, `/dev/ttyUSB1`) | RX = AD13, TX = AC14 (bank 84) | RX found by sending bytes while sampling; TX by a "send your own name" beacon on every candidate pin |
| LED1..LED4 | H9, J9, G11, H11 (bank 86) | active high; found by binary-coded blinking (5 rounds) |
| KEY1..KEY4 | K9, K10, J10, J11 (bank 86) | active low, external pull-ups |
| QSFP I2C | SCL = AE15, SDA = AE13 (bank 84) | module EEPROM at 0x50 read back: FS QSFP-LOOP-100G, SN S2401596035, 2024-01-08; the module clock-stretches |
| QSFP ModPrsL | AA13 | went high while the module was out |
| QSFP ModSelL/ResetL/LPMode | two of them are W12, W14 | both lost their (module-side) pull-up when the module was out; vendor: W12 = ResetL, W14 = LPMode, W13 = ModSelL |
| DDR4 data | bank 64, byte groups T0..T3 | DQS on pin index 6/7, DM_n on index 0, DQ on 2-5 and 8-11 of each byte group; vendor: same, plus the DQ order |
| DDR4 CK | V24 (t) / W24 (c) | |
| DDR4 address/command | 24 outputs in bank 65 | the set was known but not the order; vendor: full order (A0..A13, WE/CAS/RAS = A14..A16, BA0/1, BG0, ACT_n, CS_n, CKE, ODT) and RESET_n = P19 |

Pins that ignored the internal pull, and what the vendor table says they are:

| Measured | Pins | Vendor function |
|---|---|---|
| pulled up | AA15, AB15, Y16 (bank 84) | SD card CMD, D3 (10k pull-ups), card detect |
| pulled up | Y13 (bank 84) | QSFP IntL |
| pulled up | F9/F10, G10 (bank 86) | FMC I2C SDA/SCL, FMC power-good |
| pulled up | G9 (bank 86) | fan control |
| pulled up | J25/J26, M19 (bank 66) | camera I2C, Ethernet MDIO |
| pulled up | U25, T19 (bank 65) | DDR4 ALERT_n, PCIe PERST# (through a level shifter) |
| pulled low | K23, K25/K26, L24/L25 (bank 66) | RTL8211F RX_CTL/RXD pins, which double as PHY strap pins |
| pulled low | P19, Y23 (bank 65) | DDR4 RESET_n, DDR4 PARITY |

No I2C device answered on the pulled-up pairs at the common addresses, which fits: the FMC and
camera buses have nothing attached, and MDIO/SD are not I2C. VRP pins of banks 66 and 67 are
pulled low (DCI resistors fitted). Everything else in banks 66, 67, 87 and most of 86 floats
with nothing attached: FMC LA pairs, the 40-pin header and the MIPI lanes. AC13, a 50 MHz
"PL_CLK" in the vendor table, shows no clock on this board.

The DDR4 address/command order could not be measured: the factory MIG is not on the MicroBlaze
bus, so there is no way to make it issue chosen addresses, and its debug core only reports
calibration results. The vendor DDR4 example XDC filled that gap.

### How the pins were found

1. **Factory image, boundary scan** (`pinprobe.tcl reboot`, then `pinprobe.tcl sample` and
   `bscan.py stats|events`): IEEE 1149.1 SAMPLE captures every pad while the factory design runs.
   DDR4 DQ idle high (POD termination) and drop to data in bursts; the address/command outputs show
   as driven in bank 65; DCI makes the VRP pins toggle.
2. **Factory MIG debug core** (`ddr4_mig_status.tcl`): calibration status, 4 bytes, BIT_TIME 417 ps.
3. **pinprobe** (`gen.py`, `build.tcl pullup|pulldown`): all 204 non-DDR4 pins as high-Z inputs, built
   once with pull-ups and once with pull-downs. A pin that ignores the pull is driven by something on
   the board. Over JTAG, any subset can be driven 0/1, blinked, or made to send its own name as a
   115200 8N1 UART beacon; clock counters measure T24/U24, K22, Y15.
4. **Interactive**: blink codes for the LEDs, button presses during a 3-minute capture, unplugging the
   QSFP module during a capture, and a JTAG bit-banged I2C (`pinprobe.tcl i2csearch|i2cscan|i2cread`)
   that finds SCL/SDA by looking for an ACK at 0x50.

## Designs

- `fpga/refclk_probe` -- counts all 8 GTY refclk inputs; `xsdb read_refclk.tcl [bit] [seconds]`
  measures them against host wall-clock time.
- `fpga/gty_prbs` -- PRBS31 on all 16 GTY lanes (built-in generator/checker), one GT Wizard
  per quad, all clocked from MGTREFCLK0_225. Per-lane RX polarity, error injection,
  loopback mode, TX swing/emphasis, LPM/DFE. Build: `vivado -mode batch -source build.tcl -tclargs <rate>`
  (10.3125 or 25.78125; 25.78125 uses QPLL0 fractional-N, N = 82.5).
  Drive it with `xsdb gty.tcl program|status|test|sweep` (see the header of `gty.tcl`).
  Each injected error shows up as 2 error cycles.
- `fpga/pinprobe` -- pin-discovery design and tools (see "How the pins were found").
  `python3 gen.py` regenerates RTL/XDC from `data/pkgpins.txt` (dumped with `dump_pkgpins.tcl`);
  `vivado -mode batch -source build.tcl -tclargs pullup|pulldown`; drive it with
  `xsdb pinprobe.tcl program|clocks|drive|sample|reboot|i2csearch|i2cscan|i2cread`.
- `fpga/pinprobe/ddr4_mig_status.tcl`, `microblaze_probe.tcl` -- read the factory image's MIG debug
  core and MicroBlaze address map.

## Results (2026-11-25)

| Test | Result |
|---|---|
| JTAG, DNA, SYSMON, config status | pass |
| Refclk probe | 156.2492 MHz on MGTREFCLK0_225 (within host timing accuracy of 156.25) |
| 10.3125G QSFP loopback, 4 lanes, 30 s | 0 errors, BER < 9.6e-12 per lane; injection maps 1:1 |
| 10.3125G near-end PMA loopback, all 16 lanes, 20 s | 0 errors |
| 25.78125G near-end PMA loopback, all 16 lanes, 20 s | 0 errors, BER < 5.7e-12 per lane |
| 25.78125G QSFP loopback, DFE | lane 2 (X0Y6) locks onto an all-errors state in ~3/10 resets (BER 7.8e-3), once on lane 3 too |
| 25.78125G QSFP loopback, LPM | 0 errors in 10/10 resets and at every TX post-cursor 0..16 |
| DDR4 (factory MIG) | calibration PASS in every stage (DQS gate, write leveling, read/write deskew, complex read/write), 2400 MT/s, read margins ~41-66 taps, write margins ~157-195 taps per byte, DQS gate tracking running |
| 25.78125G QSFP loopback, LPM, 10 min soak | 0 errors on all 4 lanes, 1.55e13 bits each, BER < 1.9e-13 (95%); die peak 66.8 °C (16 GTYs at 25G), VCCINT steady 0.853 V |

DFE vs LPM: the passive QSFP loopback is a very low-loss channel, where AMD recommends LPM;
the DFE failure is an adaptation problem on that channel, not a lane fault (the same lane
is clean at 25G in PMA loopback and in LPM).

Raw data: `results/` (`factory_image/` has the factory-image captures and the full MIG
calibration dump; `pinprobe_*` are the pull test, button and QSFP-unplug captures;
`qsfp_loopback_eeprom.txt` is the module's SFF-8636 map).

## Not tested yet

- DDR4 with my own MIG (the pins are now known), PCIe x4 (needs a slot), Gigabit Ethernet,
  SD card, FMC (needs a mezzanine), 100G Ethernet through the CMAC (needs a link partner such as
  the ConnectX-4), writing the SPI flash.

## Credits and licence

Written with [Claude Code](https://claude.com/claude-code) (Anthropic) as an AI-assisted bring-up
of this board; see the commit trailers. MIT licence, see [LICENSE](LICENSE). The BSDL and package
data come from the AMD Vivado installation and are not redistributed here, except
`fpga/pinprobe/data/pkgpins.txt`, a pin list dumped from Vivado. The vendor schematic, manual
and example projects are not copied here either; get them from
[tommythorn/rk-xcku5p-f-v1.2](https://github.com/tommythorn/rk-xcku5p-f-v1.2).
