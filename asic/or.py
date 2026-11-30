#!/usr/bin/env python3
# runs flow.tcl step by step with the openroad python package
# (floorplan is made here, the tcl initialize_floorplan crashes in the wheel)
import os
import sys
import math
import faulthandler
import openroad as o
from openroad import odb

faulthandler.enable()

plat = os.environ["PLATFORM_DIR"]
design = "pipeline_top"
util = float(os.environ.get("CORE_UTIL", "40"))
margin = 12.0

tech = o.Tech()
tech.readLef(f"{plat}/lef/sky130_fd_sc_hd.tlef")
tech.readLef(f"{plat}/lef/sky130_fd_sc_hd_merged.lef")
tech.readLiberty(f"{plat}/lib/sky130_fd_sc_hd__tt_025C_1v80.lib")
d = o.Design(tech)
d.readVerilog(f"results/{design}.syn.v")
d.link(design)


def floorplan():
    fp = d.getFloorplan()
    um = d.micronToDBU
    dbu = d.getTech().getDB().getTech().getDbUnitsPerMicron()
    cell_area = sum(i.getMaster().getWidth() * i.getMaster().getHeight()
                    for i in d.getBlock().getInsts()) / dbu / dbu

    # square core sized for the target utilisation
    side = (cell_area / (util / 100.0)) ** 0.5
    w = math.ceil(side / 0.46) * 0.46
    h = math.ceil(side / 2.72) * 2.72
    die = odb.Rect(0, 0, um(w + 2 * margin), um(h + 2 * margin))
    core = odb.Rect(um(margin), um(margin), um(margin + w), um(margin + h))
    print(f"[or.py] cell area {cell_area:.1f} um^2, util {util:.0f} %, "
          f"core {w:.2f} x {h:.2f} um, die {w + 2 * margin:.2f} x {h + 2 * margin:.2f} um", flush=True)
    d.evalTclString(f"set ::synth_area {cell_area}; set ::target_util {util}")
    fp.initFloorplan(die, core, fp.findSite("unithd"))

    # same tracks as platform/make_tracks.tcl
    t = d.getTech().getDB().getTech()
    tracks = [("li1", .23, .46, .17, .34), ("met1", .17, .34, .17, .34),
              ("met2", .23, .46, .23, .46), ("met3", .34, .68, .34, .68),
              ("met4", .46, .92, .46, .92), ("met5", 1.7, 3.4, 1.7, 3.4)]
    for ln, xo, xp, yo, yp in tracks:
        fp.makeTracks(t.findLayer(ln), um(xo), um(xp), um(yo), um(yp))


script = sys.argv[1] if len(sys.argv) > 1 else "flow.tcl"
steps = open(script).read().split("#@step")
for i, chunk in enumerate(steps):
    name, _, body = chunk.partition("\n")
    name = name.strip() if i > 0 else "header"
    if i == 0:
        body = chunk
    print(f"\n[or.py] ===== step {i}: {name} =====", flush=True)
    if name == "floorplan":
        floorplan()
    d.evalTclString("set ::or_err {}\nif {[catch {\n" + body + "\n} e]} { set ::or_err $e }")
    err = d.evalTclString("set ::or_err")
    if err:
        print(f"[or.py] FAILED in step {name}: {err}", flush=True)
        sys.exit(1)

d.evalTclString("puts {[or.py] flow finished}")
