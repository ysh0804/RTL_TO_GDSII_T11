# out-of-context synthesis of the four registers at 50 MHz
# vivado -mode batch -source vivado_ooc.tcl [-tclargs xc7a35tcpg236-1]
set part [expr {[llength $argv] > 0 ? [lindex $argv 0] : "xczu7ev-ffvc1156-2-e"}]
set mods {pipe_if_id pipe_id_ex pipe_ex_mem pipe_mem_wb}
file mkdir vivado_reports

foreach m $mods {
    close_project -quiet
    create_project -in_memory -part $part
    read_verilog -sv [list ../rtl/$m.v]
    set_property include_dirs ../include [current_fileset]
    synth_design -top $m -part $part -mode out_of_context -flatten_hierarchy rebuilt

    create_clock -name clk -period 20.000 [get_ports clk]
    set_input_delay -clock clk 4.0 [get_ports -filter {DIRECTION == IN && NAME != clk}]
    set_output_delay -clock clk 4.0 [get_ports -filter {DIRECTION == OUT}]

    report_utilization -file vivado_reports/${m}_util.rpt
    report_timing_summary -file vivado_reports/${m}_timing.rpt -max_paths 5
    report_timing -max_paths 1 -file vivado_reports/${m}_worst_path.rpt

    set ff [llength [get_cells -hier -filter {PRIMITIVE_GROUP == REGISTER}]]
    set lut [llength [get_cells -hier -filter {PRIMITIVE_GROUP == LUT}]]
    set wns [get_property SLACK [get_timing_paths -max_paths 1 -setup]]
    puts "RESULT $m part=$part LUT=$lut FF=$ff WNS=$wns ns"
}
