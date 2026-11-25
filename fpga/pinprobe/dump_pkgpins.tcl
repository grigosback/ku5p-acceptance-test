create_project -in_memory -part xcku5p-ffvb676-2-i
link_design -part xcku5p-ffvb676-2-i
set fh [open pkgpins.txt w]
set p0 [lindex [get_package_pins] 0]
puts [list_property $p0]
foreach p [get_package_pins] {
  set s [get_sites -quiet -of_objects $p]
  puts $fh [join [list [get_property NAME $p] [get_property BANK $p] [get_property PIN_FUNC $p] [get_property DIFF_PAIR_PIN $p] [get_property PKGPIN_BYTEGROUP_INDEX $p] [get_property PKGPIN_NIBBLE_INDEX $p] [get_property IS_GENERAL_PURPOSE $p] [get_property -quiet BANK_TYPE [get_iobanks -quiet [get_property BANK $p]]]] "\t"]
}
close $fh
