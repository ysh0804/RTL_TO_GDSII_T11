# G11 pipeline_top - place and route (OpenROAD, sky130hd)
# run through or.py, step by step

set design pipeline_top
set res results
set rpt reports
file mkdir $res $rpt

#@step setup
read_sdc constraint.sdc

set fh [open platform/dont_use.txt r]
set dont_use [read $fh]
close $fh
set_dont_use [string trim $dont_use]

add_global_connection -net VDD -pin_pattern {^VPWR$} -power
add_global_connection -net VDD -pin_pattern {^VPB$} -power
add_global_connection -net VSS -pin_pattern {^VGND$} -ground
add_global_connection -net VSS -pin_pattern {^VNB$} -ground
global_connect

#@step floorplan
# die/core size and tracks are set in or.py (40% utilisation)
remove_buffers

#@step tapcells
tapcell -distance 14 -tapcell_master sky130_fd_sc_hd__tapvpwrvgnd_1

#@step pdn
source platform/pdn.tcl
pdngen

#@step io_pins
place_pins -hor_layers met3 -ver_layers met2 -random -min_distance 2 -min_distance_in_tracks

#@step placement
set_wire_rc -signal -layer met2
set_wire_rc -clock -layer met5
global_placement -skip_io -density 0.45
place_pins -hor_layers met3 -ver_layers met2 -min_distance 2 -min_distance_in_tracks
global_placement -density 0.45 -pad_left 1 -pad_right 1
estimate_parasitics -placement
buffer_ports -inputs -outputs -buffer_cell sky130_fd_sc_hd__buf_2
repair_design -slew_margin 40 -cap_margin 30
detailed_placement
optimize_mirroring
check_placement -verbose

#@step cts
clock_tree_synthesis -root_buf sky130_fd_sc_hd__clkbuf_16 \
    -buf_list {sky130_fd_sc_hd__clkbuf_4 sky130_fd_sc_hd__clkbuf_8} \
    -sink_clustering_enable
set_propagated_clock [all_clocks]
estimate_parasitics -placement
repair_clock_nets
detailed_placement
repair_timing -setup -hold -hold_margin 0.1
detailed_placement
check_placement -verbose
report_clock_skew > $rpt/3_cts_skew.rpt

#@step global_route
set_global_routing_layer_adjustment met1-met5 0.2
set_routing_layers -signal met1-met5 -clock met3-met5
global_route -guide_file $res/route.guide -congestion_iterations 50 -verbose
estimate_parasitics -global_routing
repair_design -slew_margin 40 -cap_margin 30
repair_timing -setup -hold -hold_margin 0.1
detailed_placement
check_placement -verbose
global_route -guide_file $res/route.guide -congestion_iterations 50
repair_antennas -iterations 5
check_placement -verbose

#@step detailed_route
detailed_route -output_drc $rpt/5_route_drc.rpt \
    -output_maze $rpt/5_route_maze.log \
    -droute_end_iter 64 -verbose 1
for {set k 0} {$k < 3} {incr k} {
    if {[repair_antennas]} {
        detailed_route -output_drc $rpt/5_route_drc.rpt -droute_end_iter 64 -verbose 1
    } else {
        break
    }
}
check_antennas -report_file $rpt/5_antenna.rpt

#@step fill
filler_placement {sky130_fd_sc_hd__fill_8 sky130_fd_sc_hd__fill_4 sky130_fd_sc_hd__fill_2 sky130_fd_sc_hd__fill_1}
check_placement -verbose

#@step write
global_connect
write_db $res/$design.odb
write_def $res/$design.def
write_verilog $res/$design.pnr.v
write_verilog -include_pwr_gnd $res/$design.pnr_pwr.v

#@step rcx_and_reports
define_process_corner -ext_model_index 0 X
extract_parasitics -ext_model_file $::env(RCX_RULES)
write_spef $res/$design.spef
read_spef $res/$design.spef
set_propagated_clock [all_clocks]
report_power > $rpt/6_power_tt.rpt

set blk [ord::get_db_block]
set dbu [[ord::get_db_tech] getDbUnitsPerMicron]
set a_std 0.0
set a_fill 0.0
set n_std 0
set n_fill 0
foreach inst [$blk getInsts] {
    set m [$inst getMaster]
    set a [expr {double([$m getWidth]) * [$m getHeight] / $dbu / $dbu}]
    if {[$m isFiller]} {
        set a_fill [expr {$a_fill + $a}]
        incr n_fill
    } else {
        set a_std [expr {$a_std + $a}]
        incr n_std
    }
}
set core [$blk getCoreArea]
set a_core [expr {double([$core dx]) * [$core dy] / $dbu / $dbu}]
set die [$blk getDieArea]
set dx [expr {double([$die dx]) / $dbu}]
set dy [expr {double([$die dy]) / $dbu}]

set f [open $rpt/6_final_area.rpt w]
puts $f "die area            : [format %.3f $dx] x [format %.3f $dy] um = [format %.0f [expr {$dx * $dy}]] um^2"
puts $f "target utilisation  : [format %.0f $::target_util] % (synthesised cells [format %.1f $::synth_area] um^2 / core)"
puts $f "core area           : [format %.1f $a_core] um^2"
puts $f "std cells (no fill) : $n_std instances, [format %.1f $a_std] um^2"
puts $f "final utilisation   : [format %.1f [expr {100.0 * $a_std / $a_core}]] %"
puts $f "filler cells        : $n_fill instances, [format %.1f $a_fill] um^2"
close $f
report_clock_skew > $rpt/6_clock_skew.rpt
puts "FLOW_DONE"
