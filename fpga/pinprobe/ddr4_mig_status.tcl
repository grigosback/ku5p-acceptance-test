# Dump the DDR4 calibration status of the running design (needs a MIG with its debug core, e.g. the factory image).
# Usage: hw_server &  then  vivado -mode batch -source ddr4_mig_status.tcl
open_hw_manager
connect_hw_server -url localhost:3121   ;# start hw_server first
open_hw_target
set d [lindex [get_hw_devices xcku5p*] 0]
current_hw_device $d
refresh_hw_device $d
puts "MIGS: [get_hw_migs -quiet]"
puts "AXIS: [get_hw_axis -quiet]"
puts "ILAS: [get_hw_ilas -quiet]  VIOS: [get_hw_vios -quiet]"
foreach m [get_hw_migs -quiet] {
  refresh_hw_mig $m
  foreach p [list_property $m] { puts "$p = [get_property $p $m]" }
}
