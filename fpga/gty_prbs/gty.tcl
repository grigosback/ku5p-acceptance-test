# xsdb driver for gty_prbs_top (BSCANE2 USER4).
#   xsdb gty.tcl program <bitfile>
#   xsdb gty.tcl status
#   xsdb gty.tcl test <seconds> <line_rate_gbps> [loopback=0] [diff=0x18] [post=0] [pre=0] [lpm=0]
#   xsdb gty.tcl sweep <seconds> <line_rate_gbps> <lanes e.g. 4,5,6,7> <settings: diff/post/pre/lpm ...>
set L 1696
set CW 96
set KEY 0xA5
set ::ctrl 0

proc init {} {
    connect
    after 1500
    jtag targets -set -filter {name =~ "xcku5p*"}
}
proc dr_read {} {
    set s [jtag sequence]
    $s irshift -state IDLE -hex 6 23
    $s drshift -state IDLE -capture -tdi 0 [expr {$::L + 1}]
    set r [$s run -bits]
    $s clear
    return [string range $r 1 end]     ;# drop the stale first TDO bit
}
proc fld {b off w} {
    set s [string reverse [string range $b $off [expr {$off + $w - 1}]]]
    return [expr "0b$s"]
}
proc ctrl_write {c} {
    set ::ctrl $c
    set c [expr {($c & ((1 << 88) - 1)) | ($::KEY << 88)}]
    set bits [string repeat 0 [expr {$::L - $::CW}]]
    for {set i 0} {$i < $::CW} {incr i} { append bits [expr {($c >> $i) & 1}] }
    set s [jtag sequence]
    $s irshift -state IDLE -hex 6 23
    $s drshift -state IDLE -bits $::L $bits
    $s run
    $s clear
}
proc setbit {c bit v} { return [expr {$v ? ($c | (1 << $bit)) : ($c & ~(1 << $bit))}] }
proc pulse {bit} { ctrl_write [setbit $::ctrl $bit 1]; after 20; ctrl_write [setbit $::ctrl $bit 0]; after 20 }
proc toggle {bit} { ctrl_write [expr {$::ctrl ^ (1 << $bit)}]; after 30 }
proc parse {b} {
    set d [dict create magic [format %08X [fld $b 0 32]] ctrl [format %024X [fld $b 32 96]]]
    for {set q 0} {$q < 4} {incr q} {
        set o [expr {128 + 40*$q}]
        dict set d q$q flags [fld $b $o 8]
        dict set d q$q injected [fld $b [expr {$o + 8}] 32]
    }
    for {set l 0} {$l < 16} {incr l} {
        set o [expr {288 + 88*$l}]
        dict set d l$l flags  [fld $b $o 8]
        dict set d l$l locked [fld $b [expr {$o + 8}] 48]
        dict set d l$l errs   [fld $b [expr {$o + 56}] 32]
    }
    return $d
}
proc snap {} { toggle 2; return [parse [dr_read]] }
proc lname {l} { return [format "X0Y%-2d q%d.%d" $l [expr {224 + $l/4}] [expr {$l % 4}]] }
proc show_flags {d} {
    puts "magic [dict get $d magic]  ctrl [dict get $d ctrl]"
    for {set q 0} {$q < 4} {incr q} {
        set f [dict get $d q$q flags]
        puts [format "quad %d: tx_active=%d rx_active=%d tx_done=%d rx_done=%d cdr_stable=%d" [expr {224+$q}] \
            [expr {$f&1}] [expr {($f>>1)&1}] [expr {($f>>2)&1}] [expr {($f>>3)&1}] [expr {($f>>4)&1}]]
    }
    for {set l 0} {$l < 16} {incr l} {
        set f [dict get $d l$l flags]
        puts [format "  %s pgood=%d txpma=%d rxpma=%d cdrlock=%d prbs_locked=%d err_seen=%d" [lname $l] \
            [expr {$f&1}] [expr {($f>>1)&1}] [expr {($f>>2)&1}] [expr {($f>>3)&1}] [expr {($f>>4)&1}] [expr {($f>>5)&1}]]
    }
}
proc settings {lb diff post pre lpm} {
    return [expr {($lb << 4) | ($lpm << 7) | ($diff << 40) | ($post << 45) | ($pre << 50)}]
}
proc locked {d l} { return [expr {([dict get $d l$l flags] >> 4) & 1}] }

set cmd [lindex $argv 0]
init
switch -- $cmd {
    program {
        targets -set -filter {name =~ "xcku5p*"}
        fpga -file [lindex $argv 1]
        after 1000
        jtag targets -set -filter {name =~ "xcku5p*"}
        set d [parse [dr_read]]
        puts "programmed, magic [dict get $d magic]"
    }
    status { show_flags [parse [dr_read]] }
    sweep {
        lassign [lrange $argv 1 3] secs rate lanes
        set lanes [split $lanes ,]
        set bpc [expr {$rate > 16.375 ? 128 : 64}]
        foreach st [lrange $argv 4 end] {
            lassign [split $st /] diff post pre lpm
            set base [settings 0 $diff $post $pre $lpm]
            ctrl_write [expr {$base | 1}]; after 200; ctrl_write $base; after 1500
            pulse 1
            after [expr {int($secs * 1000)}]
            set d [snap]
            set line [format "diff=0x%02X post=%2d pre=%2d %s |" $diff $post $pre [expr {$lpm ? "LPM" : "DFE"}]]
            foreach l $lanes {
                set lk [dict get $d l$l locked]; set er [dict get $d l$l errs]
                set ber [expr {$lk == 0 ? "nolock" : ($er == 0 ? [format "<%.0e" [expr {3.0 / ($lk * $bpc)}]] : [format %.1e [expr {$er / double($lk * $bpc)}]])}]
                append line [format " L%-2d %-8s" $l $ber]
            }
            puts $line
        }
    }
    test {
        set secs [lindex $argv 1]
        set rate [lindex $argv 2]
        set dflt {0 0x18 0 0 0}
        foreach v {lb diff post pre lpm} i {3 4 5 6 7} {
            set $v [expr {[llength $argv] > $i ? [lindex $argv $i] : [lindex $dflt [expr {$i - 3}]]}]
        }
        set bpc  [expr {$rate > 16.375 ? 128 : 64}]   ;# bits per RX user-clock cycle
        set base [settings $lb $diff $post $pre $lpm]
        puts [format "settings: loopback=%d TXDIFFCTRL=0x%02X post=%d pre=%d %s" $lb $diff $post $pre [expr {$lpm ? "LPM" : "DFE"}]]
        # reset everything with the chosen settings, polarity normal
        ctrl_write [expr {$base | 1}]
        after 200
        ctrl_write $base
        after 1500
        set d [parse [dr_read]]
        show_flags $d
        # polarity search on lanes that are not locked
        set pol 0
        for {set l 0} {$l < 16} {incr l} { if {![locked $d $l]} { set pol [expr {$pol | (1 << (8+$l))}] } }
        if {$pol} {
            ctrl_write [expr {$::ctrl | $pol}]
            after 500
            set d2 [parse [dr_read]]
            for {set l 0} {$l < 16} {incr l} {
                if {($pol >> (8+$l)) & 1} {
                    if {[locked $d2 $l]} { puts "  [lname $l]: locks with RX polarity inverted" } \
                    else { ctrl_write [setbit $::ctrl [expr {8+$l}] 0] }
                }
            }
            after 300
        }
        set d [parse [dr_read]]
        set good {}
        for {set l 0} {$l < 16} {incr l} { if {[locked $d $l]} { lappend good $l } }
        puts "lanes locked: [llength $good] -> [join [lmap l $good {lname $l}] {, }]"
        # timed BER run
        pulse 1
        set t0 [clock milliseconds]
        set step [expr {max(1, $secs / 10)}]
        for {set t 0} {$t < $secs} {incr t $step} {
            after [expr {$step * 1000}]
            set d [snap]
            set e 0; foreach l $good { incr e [dict get $d l$l errs] }
            puts [format "  t=%4ds  error cycles on locked lanes: %d" [expr {$t + $step}] $e]
        }
        set dt [expr {([clock milliseconds] - $t0) / 1000.0}]
        set d [snap]
        puts "\nBER run: [format %.1f $dt] s at $rate Gb/s, PRBS31, loopback=$lb"
        for {set l 0} {$l < 16} {incr l} {
            set lk [dict get $d l$l locked]
            set er [dict get $d l$l errs]
            set bits [expr {$lk * double($bpc)}]
            set ber [expr {$bits > 0 ? ($er > 0 ? [format %.2e [expr {$er / $bits}]] : "< [format %.2e [expr {3.0 / $bits}]] (95%)") : "-"}]
            set lp [expr {$dt > 0 ? 100.0 * $lk / ($dt * $rate * 1e9 / $bpc) : 0}]
            puts [format "  %s locked %5.1f%%  bits %.3e  err_cycles %-6d BER %s" [lname $l] [expr {min($lp,100.0)}] $bits $er $ber]
        }
        # error-injection mapping: inject on one TX lane, see which RX lanes count it
        puts "\nError injection (TX lane -> RX lanes that saw it):"
        foreach tl $good {
            set before [snap]
            ctrl_write [expr {($::ctrl & ~(0xFFFF << 24)) | (1 << (24 + $tl))}]
            for {set k 0} {$k < 5} {incr k} { toggle 3 }
            after 100
            set after_ [snap]
            set hits {}
            for {set l 0} {$l < 16} {incr l} {
                set de [expr {[dict get $after_ l$l errs] - [dict get $before l$l errs]}]
                if {$de > 0} { lappend hits "[lname $l] (+$de)" }
            }
            puts "  TX [lname $tl] x5 -> [expr {[llength $hits] ? [join $hits {, }] : {nothing}}]"
        }
        ctrl_write [expr {$::ctrl & ~(0xFFFF << 24)}]
        puts "\nctrl [format %024X $::ctrl] (rx polarity mask [format %04X [expr {($::ctrl >> 8) & 0xFFFF}]])"
    }
}
