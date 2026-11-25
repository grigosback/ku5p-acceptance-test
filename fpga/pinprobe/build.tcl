# vivado -mode batch -source build.tcl -tclargs <pullup|pulldown>
set pull [lindex $argv 0]
set here [file dirname [file normalize [info script]]]
set out  $here/out
file mkdir $out
read_verilog $here/rtl/pinprobe.v
read_xdc     $here/constraints/pinprobe_$pull.xdc
synth_design -top pinprobe -part xcku5p-ffvb676-2-i
opt_design
place_design
route_design
report_timing_summary -file $out/timing_$pull.rpt
report_drc -file $out/drc_$pull.rpt
write_bitstream -force $out/pinprobe_$pull.bit
