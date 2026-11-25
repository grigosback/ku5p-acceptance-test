# Build the KU5P all-lane GTY PRBS tester.
# Usage: vivado -mode batch -source build.tcl -tclargs [line_rate_gbps]   (default 10.3125)
set part      xcku5p-ffvb676-2-i
set line_rate [expr {[llength $argv] > 0 ? [lindex $argv 0] : 10.3125}]
set tag       [string map {. p} $line_rate]
set here      [file normalize [file dirname [info script]]]
set build     [file join $here build_$tag]
set out       [file join $here out]
file delete -force $build
file mkdir $build $out [file join $build ip]

create_project prj [file join $build prj] -part $part
set_property target_language Verilog [current_project]
add_files [glob [file join $here rtl *.v]]
add_files -fileset constrs_1 [file join $here constraints gty_prbs.xdc]
source [file join $here gt_ip.tcl]
foreach ip [get_ips gt_q*] { create_ip_run $ip }
set_property top gty_prbs_top [current_fileset]
update_compile_order -fileset sources_1

launch_runs impl_1 -to_step write_bitstream -jobs 8
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
    error "Implementation failed; see [get_property DIRECTORY [get_runs impl_1]]/runme.log"
}
set impl_dir [get_property DIRECTORY [get_runs impl_1]]
file copy -force [file join $impl_dir gty_prbs_top.bit] [file join $out gty_prbs_$tag.bit]
open_run impl_1
report_timing_summary -file [file join $out timing_$tag.rpt]
report_utilization    -file [file join $out utilization_$tag.rpt]
puts "BITSTREAM_OK [file join $out gty_prbs_$tag.bit] WNS=[get_property STATS.WNS [get_runs impl_1]] WHS=[get_property STATS.WHS [get_runs impl_1]]"
