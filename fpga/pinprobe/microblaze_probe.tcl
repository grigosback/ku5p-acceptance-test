# Inspect the factory image's MicroBlaze over its MDM (xsdb). Halts the CPU briefly, then resumes.
# Usage: xsdb microblaze_probe.tcl
connect
after 1500
targets -set -filter {name =~ "MicroBlaze #0*"}
stop
puts "PC [rrd pc]"
set hits {}
for {set h 0} {$h < 256} {incr h} {
    set a [expr {$h << 24}]
    if {[catch {set v [lindex [mrd -force -value $a 1] 0]}]} { continue }
    if {$v != 0xDEC0DE1C} { lappend hits [format "0x%08X=0x%08X" $a $v] }
}
puts "responding 16 MB regions: $hits"
con
