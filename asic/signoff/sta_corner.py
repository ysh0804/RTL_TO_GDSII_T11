#!/usr/bin/env python3
# sign-off sta of the routed design with the openrcx spef
# usage: sta_corner.py tt
import os
import sys
import openroad as o

libs = {"tt": "tt_025C_1v80"}
c = sys.argv[1]
pdk = os.environ["PDK_ROOT"] + "/sky130A/libs.ref/sky130_fd_sc_hd/lib"

tech = o.Tech()
tech.readLiberty(f"{pdk}/sky130_fd_sc_hd__{libs[c]}.lib")
d = o.Design(tech)
d.readDb("results/pipeline_top.odb")
tcl = d.evalTclString

tcl("read_sdc constraint.sdc")
tcl("set_propagated_clock [all_clocks]")
tcl("read_spef results/pipeline_top.spef")
tcl(f"report_checks -path_delay max -fields {{slew cap input_pins fanout}} -digits 3 > reports/6_sta_{c}_setup.rpt")
tcl(f"report_checks -path_delay min -fields {{slew cap input_pins fanout}} -digits 3 > reports/6_sta_{c}_hold.rpt")
tcl(f"report_check_types -max_slew -max_capacitance -max_fanout -violators > reports/6_drv_{c}.rpt")

ws = float(tcl("sta::worst_slack_cmd max")) * 1e9
wh = float(tcl("sta::worst_slack_cmd min")) * 1e9
ts = float(tcl("sta::total_negative_slack_cmd max")) * 1e9
th = float(tcl("sta::total_negative_slack_cmd min")) * 1e9
ndrv = sum(1 for l in open(f"reports/6_drv_{c}.rpt") if "VIOLATED" in l)

line = (f"{c}  {libs[c]:14s}  setup WNS {ws:7.3f} ns  TNS {ts:6.3f}  |  "
        f"hold WNS {wh:6.3f} ns  TNS {th:6.3f}  |  slew/cap/fanout violations {ndrv}")
print(line)
with open(f"reports/6_sta_{c}_summary.rpt", "w") as f:
    f.write(line + "\n")
