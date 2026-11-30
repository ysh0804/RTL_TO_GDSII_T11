set pdk $::env(PDK_ROOT)/sky130A
set lay [readnet spice results/pipeline_top.lvs.spice]
set sch [readnet spice $pdk/libs.ref/sky130_fd_sc_hd/spice/sky130_fd_sc_hd.spice]
readnet spice results/pipeline_top.sch.spice $sch
lvs "$lay pipeline_top" "$sch pipeline_top" $pdk/libs.tech/netgen/sky130A_setup.tcl reports/8_lvs.rpt -json
