#!/usr/bin/env python3
# post-synthesis sta + power on the yosys netlist (tt corner, ideal clock, no wires)
import os
import openroad as o

plat = os.environ["PLATFORM_DIR"]
lib = os.environ["PDK_ROOT"] + "/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
r = "reports/1_post_synth"
vcd = "results/gls_synth.vcd"

tech = o.Tech()
tech.readLef(f"{plat}/lef/sky130_fd_sc_hd.tlef")
tech.readLef(f"{plat}/lef/sky130_fd_sc_hd_merged.lef")
tech.readLiberty(lib)
d = o.Design(tech)
d.readVerilog("results/pipeline_top.syn.v")
d.link("pipeline_top")
tcl = d.evalTclString

tcl("read_sdc constraint.sdc")
tcl(f"report_checks -path_delay max -fields {{slew cap input_pins fanout}} -digits 3 > {r}_sta_setup.rpt")
tcl(f"report_checks -path_delay min -fields {{slew cap input_pins fanout}} -digits 3 > {r}_sta_hold.rpt")
tcl(f"report_check_types -max_slew -max_capacitance -max_fanout -violators > {r}_drv.rpt")
tcl(f"check_setup -verbose > {r}_check_setup.rpt")

ws = float(tcl("sta::worst_slack_cmd max")) * 1e9
wh = float(tcl("sta::worst_slack_cmd min")) * 1e9
ts = float(tcl("sta::total_negative_slack_cmd max")) * 1e9
th = float(tcl("sta::total_negative_slack_cmd min")) * 1e9

# use the switching activity of the gate level sim if it is there
if os.path.exists(vcd):
    tcl(f"read_vcd -scope tb_gls/gl {vcd}")
    act = "activity from gate-level simulation (results/gls_synth.vcd)"
else:
    act = "default activity"
tcl(f"report_power > {r}_power.rpt")
with open(f"{r}_power.rpt", "a") as f:
    f.write(f"\n(switching activity: {act})\n")

ndrv = sum(1 for l in open(f"{r}_drv.rpt") if "VIOLATED" in l)
line = (f"post-synthesis tt_025C_1v80  setup WNS {ws:7.3f} ns  TNS {ts:6.3f}  |  "
        f"hold WNS {wh:6.3f} ns  TNS {th:6.3f}  |  slew/cap/fanout violations {ndrv}")
print(line)
with open(f"{r}_sta_summary.rpt", "w") as f:
    f.write(line + "\n")
