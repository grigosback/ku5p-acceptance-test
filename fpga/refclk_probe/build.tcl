set here [file dirname [file normalize [info script]]]
set out  $here/out
file mkdir $out
read_verilog $here/rtl/refclk_probe.v
read_xdc     $here/constraints/refclk_probe.xdc
synth_design -top refclk_probe -part xcku5p-ffvb676-2-i
opt_design
place_design
route_design
report_timing_summary -file $out/timing.rpt
write_bitstream -force $out/refclk_probe.bit
