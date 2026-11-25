# xsdb script: program (optional) and measure all 8 MGTREFCLK inputs.
# usage: xsdb read_refclk.tcl [bitfile] [seconds]
set bit  [lindex $argv 0]
set secs [expr {[llength $argv] > 1 ? [lindex $argv 1] : 20}]
connect
after 1500
if {$bit ne ""} {
    targets -set -filter {name =~ "xcku5p*"}
    fpga -file $bit
    after 1000
}
jtag targets -set -filter {name =~ "xcku5p*"}
proc rd {} {
    set s [jtag sequence]
    $s irshift -state IDLE -hex 6 23
    $s drshift -state IDLE -capture -tdi 0 417
    set t0 [clock microseconds]
    set r [$s run -bits]
    set t1 [clock microseconds]
    $s clear
    # -bits: index 0 = first bit out of TDO. Bit 0 is the stale negedge register; drop it.
    set v 0
    set n [string length $r]
    for {set k [expr {$n - 1}]} {$k >= 1} {incr k -1} {
        set v [expr {($v << 1) | [string index $r $k]}]
    }
    return [list [expr {($t0 + $t1) / 2}] $v]
}
lassign [rd] ta va
set magic [format %08X [expr {$va & 0xFFFFFFFF}]]
puts "magic $magic"
after [expr {int($secs * 1000)}]
lassign [rd] tb vb
set dt [expr {($tb - $ta) / 1e6}]
set names {224.0 224.1 225.0 225.1 226.0 226.1 227.0 227.1}
set M [expr {(1 << 48) - 1}]
for {set i 0} {$i < 8} {incr i} {
    set ca [expr {($va >> (32 + 48*$i)) & $M}]
    set cb [expr {($vb >> (32 + 48*$i)) & $M}]
    set f [expr {(($cb - $ca) & $M) / $dt / 1e6}]
    puts [format "MGTREFCLK%s_%s  %12.6f MHz" [lindex [split [lindex $names $i] .] 1] [lindex [split [lindex $names $i] .] 0] $f]
}
puts [format "window %.3f s" $dt]
