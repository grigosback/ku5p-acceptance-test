# xsdb driver for pinprobe (BSCANE2 USER4) + raw boundary-scan sampling.
#   xsdb pinprobe.tcl program <bitfile>
#   xsdb pinprobe.tcl clocks [seconds=5]
#   xsdb pinprobe.tcl drive <off|0|1|blink|beacon> [pins...|all]   pins = names (AD14) or bank:84
#   xsdb pinprobe.tcl sample <n> <gap_ms> <outfile>        IEEE 1149.1 SAMPLE of all 1113 cells
#   xsdb pinprobe.tcl reboot                               JPROGRAM: reload the factory image from flash
set here [file dirname [file normalize [info script]]]
set N 204
set CW [expr {$N + 10}]
set W 48
set L [expr {max($CW, 32 + 4*$W)}]

set ::pins {}
set ::bank {}
set fh [open $here/data/probe_pins.txt]
while {[gets $fh line] >= 0} {
    lassign [split $line \t] idx pin bnk
    lappend ::pins $pin
    lappend ::bank $bnk
}
close $fh
if {[llength $::pins] != $N} { error "probe_pins.txt has [llength $::pins] pins, expected $N" }

proc init {} {
    connect
    after 1500
    jtag targets -set -filter {name =~ "xcku5p*"}
}
proc dr_read {} {
    set s [jtag sequence]
    $s irshift -state IDLE -hex 6 23
    $s drshift -state IDLE -capture -tdi 0 [expr {$::L + 1}]
    set t0 [clock microseconds]
    set r [$s run -bits]
    set t1 [clock microseconds]
    $s clear
    return [list [expr {($t0 + $t1) / 2}] [string range $r 1 end]]
}
proc fld {b off w} {
    set s [string reverse [string range $b $off [expr {$off + $w - 1}]]]
    return [expr "0b$s"]
}
proc ctrl_write {mode mask} {
    # ctrl = {key 0xA5, mode[1:0], mask[N-1:0]} in the top CW bits of the L-bit register
    set bits [string repeat 0 [expr {$::L - $::CW}]]
    for {set i 0} {$i < $::N} {incr i} { append bits [expr {[lsearch -exact -integer $mask $i] >= 0 ? 1 : 0}] }
    append bits [expr {$mode & 1}] [expr {($mode >> 1) & 1}]
    foreach b {1 0 1 0 0 1 0 1} { append bits $b }   ;# 0xA5, LSB first
    set s [jtag sequence]
    $s irshift -state IDLE -hex 6 23
    $s drshift -state IDLE -bits $::L $bits
    $s run
    $s clear
}

# ---------------- open-drain I2C bit-banging over JTAG ----------------
# Pins are pulled low by driving 0 through pinprobe (mode 0); released pins are high-Z and rely on
# the board pull-ups. Pin levels are read back with IEEE 1149.1 SAMPLE. Every step runs as its own
# JTAG sequence and SCL is polled after each release, because the QSFP module clock-stretches.
proc pidx {p} {
    set i [lsearch -exact $::pins $p]
    if {$i < 0} { error "pin $p is not a probe pin" }
    return $i
}
proc ctrl_bits {mode mask} {
    set bits [string repeat 0 [expr {$::L - $::CW}]]
    for {set i 0} {$i < $::N} {incr i} { append bits [expr {[lsearch -exact -integer $mask $i] >= 0 ? 1 : 0}] }
    append bits [expr {$mode & 1}] [expr {($mode >> 1) & 1}]
    foreach b {1 0 1 0 0 1 0 1} { append bits $b }
    return $bits
}
set ::bsr_in [dict create]
# BSDL: $KU5P_BSDL, else the Vivado/Vitis install tree
set bsdl_rel data/parts/xilinx/kintexuplus/public/bsdl/xcku5p_ffvb676.bsd
set bsdl /opt/Xilinx/2026.1/$bsdl_rel
foreach v {XILINX_VIVADO XILINX_VITIS} {
    if {[info exists ::env($v)] && [file exists $::env($v)/../$bsdl_rel]} { set bsdl $::env($v)/../$bsdl_rel }
}
if {[info exists ::env(KU5P_BSDL)]} { set bsdl $::env(KU5P_BSDL) }
set bf [open $bsdl]
foreach line [split [read $bf] \n] {
    if {[regexp {"\s*(\d+)\s+\(BC_2,\s*IO_(\w+),\s*input,} $line -> n p]} { dict set ::bsr_in $p $n }
}
close $bf
proc i2c_begin {scl sda hold} {
    set ::i2c [dict create scl [pidx $scl] sda [pidx $sda] cscl [dict get $::bsr_in $scl] csda [dict get $::bsr_in $sda] hold [lmap p $hold {pidx $p}]]
}
proc i2c_pins {} {
    set s [jtag sequence]
    $s irshift -state IDLE -hex 6 01
    $s drshift -state IDLE -capture -tdi 0 1113
    set r [$s run -bits]
    $s clear
    return [list [string index $r [dict get $::i2c cscl]] [string index $r [dict get $::i2c csda]]]
}
proc i2c_set {sl dl} {
    set m [dict get $::i2c hold]
    if {$sl} { lappend m [dict get $::i2c scl] }
    if {$dl} { lappend m [dict get $::i2c sda] }
    set s [jtag sequence]
    $s irshift -state IDLE -hex 6 23
    $s drshift -state IDLE -bits $::L [ctrl_bits 0 $m]
    $s run
    $s clear
    if {!$sl} {                                   ;# SCL released: wait for clock stretching to end
        set t0 [clock milliseconds]
        while {[lindex [i2c_pins] 0] ne "1"} {
            if {[clock milliseconds] - $t0 > 200} { error "SCL stuck low" }
        }
    }
}
proc i2c_sda {} { return [lindex [i2c_pins] 1] }
proc i2c_start {} { i2c_set 0 0; i2c_set 0 1; i2c_set 1 1 }
proc i2c_stop {} { i2c_set 1 1; i2c_set 0 1; i2c_set 0 0 }
proc i2c_wbyte {v} {
    for {set b 7} {$b >= 0} {incr b -1} {
        set d [expr {(($v >> $b) & 1) ? 0 : 1}]
        i2c_set 1 $d; i2c_set 0 $d; i2c_set 1 $d
    }
    i2c_set 1 0; i2c_set 0 0; set ack [i2c_sda]; i2c_set 1 0
    return [expr {$ack eq "0"}]
}
proc i2c_rbyte {ack} {
    set v 0
    for {set b 7} {$b >= 0} {incr b -1} {
        i2c_set 1 0; i2c_set 0 0; set v [expr {($v << 1) | [i2c_sda]}]; i2c_set 1 0
    }
    i2c_set 1 $ack; i2c_set 0 $ack; i2c_set 1 $ack
    return $v
}
proc i2c_release {} { i2c_set 0 0 }
proc i2c_probe {scl sda hold addr} {
    i2c_begin $scl $sda $hold
    if {[catch {
        i2c_set 0 0; after 5                      ;# ModSelL setup
        i2c_start; set ok [i2c_wbyte [expr {$addr << 1}]]; i2c_stop
    }]} { set ok 0 }
    catch { i2c_begin $scl $sda {}; i2c_release }
    return $ok
}
proc i2c_read {scl sda hold addr reg n} {
    i2c_begin $scl $sda $hold
    i2c_set 0 0; after 5
    i2c_start
    if {![i2c_wbyte [expr {$addr << 1}]] || ![i2c_wbyte $reg]} { i2c_stop; error "no ACK on pointer write" }
    i2c_set 1 0; i2c_set 0 0; i2c_set 0 1; i2c_set 1 1   ;# repeated START
    if {![i2c_wbyte [expr {($addr << 1) | 1}]]} { i2c_stop; error "no ACK on read address" }
    set bytes {}
    for {set k 0} {$k < $n} {incr k} { lappend bytes [i2c_rbyte [expr {$k < $n - 1}]] }
    i2c_stop
    i2c_begin $scl $sda {}; i2c_release
    return $bytes
}

set cmd [lindex $argv 0]
switch -- $cmd {
    i2csearch {
        # i2csearch <addr7> <candidates csv> <hold candidates csv, "-" = none>
        lassign [lrange $argv 1 3] addr cands holds
        init
        set cands [split $cands ,]
        set holds [split $holds ,]
        foreach scl $cands {
            foreach sda $cands {
                if {$scl eq $sda} continue
                foreach h $holds {
                    set hl [expr {$h eq "-" ? {} : [list $h]}]
                    if {[i2c_probe $scl $sda $hl $addr]} { puts "ACK: SCL=$scl SDA=$sda hold-low=$h" }
                }
            }
        }
        i2c_begin [lindex $cands 0] [lindex $cands 1] {}; i2c_set 0 0; $::seq run; $::seq clear
        puts "search done"
    }
    i2cscan {
        # i2cscan <scl> <sda> [addr csv] : probe 7-bit addresses (default 0x08..0x77; ~1 s per address)
        lassign [lrange $argv 1 3] scl sda alist
        init
        i2c_begin $scl $sda {}
        if {[catch {i2c_release} e]} { puts "SCL=$scl SDA=$sda: $e"; exit }
        lassign [i2c_pins] a b
        if {$a ne "1" || $b ne "1"} { puts "SCL=$scl SDA=$sda: bus not idle (SCL=$a SDA=$b)"; exit }
        set found {}
        if {$alist eq ""} { for {set a 0x08} {$a <= 0x77} {incr a} { lappend alist $a } } else { set alist [split $alist ,] }
        foreach a $alist {
            if {[i2c_probe $scl $sda {} $a]} { lappend found [format 0x%02X $a] }
        }
        puts "SCL=$scl SDA=$sda: [expr {[llength $found] ? [join $found] : "no devices"}]"
    }
    i2cread {
        # i2cread <scl> <sda> <hold csv or -> <addr7> <reg> <n>
        lassign [lrange $argv 1 6] scl sda h addr reg n
        init
        set hl [expr {$h eq "-" ? {} : [split $h ,]}]
        set out {}
        for {set off 0} {$off < $n} {incr off 16} {
            set k [expr {min(16, $n - $off)}]
            set b [i2c_read $scl $sda $hl $addr [expr {$reg + $off}] $k]
            puts [format "%02X: %s" [expr {$reg + $off}] [join [lmap x $b {format %02X $x}] " "]]
        }
    }
    program {
        connect
        after 1500
        targets -set -filter {name =~ "xcku5p*"}
        fpga -file [lindex $argv 1]
        after 500
        jtag targets -set -filter {name =~ "xcku5p*"}
        lassign [dr_read] t b
        puts "magic [format %08X [fld $b 0 32]]"
    }
    reboot {
        init
        set s [jtag sequence]
        $s irshift -state IDLE -hex 6 0b
        $s run
        $s clear
        after 3000
        puts "JPROGRAM sent; factory image reloading from flash"
    }
    clocks {
        set secs [expr {[llength $argv] > 1 ? [lindex $argv 1] : 5}]
        init
        lassign [dr_read] ta a
        if {[format %08X [fld $a 0 32]] ne "919E0BE5"} { error "pinprobe not loaded (magic [format %08X [fld $a 0 32]])" }
        after [expr {int($secs * 1000)}]
        lassign [dr_read] tb b
        set dt [expr {($tb - $ta) / 1e6}]
        set M [expr {(1 << $::W) - 1}]
        set d {}
        for {set i 0} {$i < 4} {incr i} {
            set o [expr {32 + $::W * $i}]
            lappend d [expr {([fld $b $o $::W] - [fld $a $o $::W]) & $M}]
        }
        set ref [lindex $d 0]
        foreach i {0 1 2 3} nm {"MGTREFCLK0_225 (V7)" "T24/U24 diff" "K22" "Y15"} {
            set f_host [expr {[lindex $d $i] / $dt / 1e6}]
            set f_ref  [expr {$ref ? [lindex $d $i] * 156.25 / double($ref) : 0}]
            puts [format "%-22s %12.6f MHz (host time)  %12.6f MHz (vs 156.25 refclk)" $nm $f_host $f_ref]
        }
        puts [format "window %.3f s" $dt]
    }
    drive {
        set m [dict get {off 0 0 0 1 1 blink 2 beacon 3} [lindex $argv 1]]
        set sel {}
        foreach p [lrange $argv 2 end] {
            if {$p eq "all"} {
                for {set i 0} {$i < $::N} {incr i} { lappend sel $i }
            } elseif {[string match bank:* $p]} {
                set bk [string range $p 5 end]
                for {set i 0} {$i < $::N} {incr i} { if {[lindex $::bank $i] eq $bk} { lappend sel $i } }
            } else {
                set i [lsearch -exact $::pins $p]
                if {$i < 0} { error "pin $p is not a probe pin" }
                lappend sel $i
            }
        }
        if {[lindex $argv 1] eq "off"} { set sel {} }
        init
        ctrl_write $m $sel
        puts "driving [llength $sel] pins, mode [lindex $argv 1]"
    }
    sample {
        lassign [lrange $argv 1 3] n gap out
        init
        set fo [open $out w]
        set t0 [clock milliseconds]
        for {set i 0} {$i < $n} {incr i} {
            set s [jtag sequence]
            $s irshift -state IDLE -hex 6 01
            $s drshift -state IDLE -capture -tdi 0 1113
            puts $fo "[expr {[clock milliseconds] - $t0}] [$s run -bits]"
            $s clear
            if {$gap} { after $gap }
        }
        close $fo
        puts "done $n samples in [expr {[clock milliseconds] - $t0}] ms"
    }
    default { puts "usage: see header" }
}
