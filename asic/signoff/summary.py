#!/usr/bin/env python3
# prints the sign-off numbers of one run
import os
import re


def grab(path, pat, default="n/a"):
    try:
        m = re.findall(pat, open(path).read())
        return m[-1] if m else default
    except OSError:
        return default


def read(path, default=""):
    return open(path).read().strip() if os.path.exists(path) else default


pnr = "logs/2_pnr.log"
drt = grab(pnr, r"DRT-0199\]\s+Number of violations = (\d+)")
ant_net = grab("reports/5_antenna.rpt", r"(\d+) net violations", None) or grab(pnr, r"ANT-0002\] Found (\d+) net violations")
ant_pin = grab(pnr, r"ANT-0001\] Found (\d+) pin violations")
magic = grab("logs/4_magic_drc.log", r"MAGIC_DRC_TOTAL (\d+)")
lvs = "CLEAN (circuits match uniquely)" if "Circuits match uniquely" in read("logs/6_lvs.log") else "MISMATCH"
dev = grab("logs/6_lvs.log", r"Circuit 1 contains (\d+) devices")
ff = grab("reports/synth_stat.txt", r"(\d+)\s+[\d.E+]+\s+sky130_fd_sc_hd__dfxtp_1")
eff = grab("reports/synth_stat.txt", r"(\d+)\s+[\d.E+]+\s+sky130_fd_sc_hd__edfxtp_1")
sta = read("reports/6_sta_tt_summary.rpt")
nff = int(ff) + int(eff) if ff != "n/a" and eff != "n/a" else "n/a"

print("==================== pipeline_top -- SKY130HD sign-off summary ====================")
print(f"flip-flops (synthesis)       : {nff}  (dfxtp_1 {ff}, edfxtp_1 {eff})")
print("post-synthesis (Yosys netlist, ideal clock, no wires):")
print("   " + read("reports/1_post_synth_sta_summary.rpt", "n/a"))
print("   gate-level sim vs RTL : " + grab("logs/1_gls_synth.log", r"(GLS: .*)"))
print("post-layout:")
print(read("reports/6_final_area.rpt"))
print(f"detailed-route DRC (TritonRoute) : {drt}")
print(f"antenna violations (nets/pins)   : {ant_net} / {ant_pin}")
print(f"Magic DRC, drc(full), sky130A    : {magic}")
print(f"LVS (Magic extract + netgen)     : {lvs}, {dev} cell instances")
print("STA at 50 MHz (20 ns), 4 ns I/O delay, OpenRCX parasitics, typical corner:")
print("   " + sta)
print("gate-level sim of routed netlist vs RTL: " + grab("logs/8_gls_route.log", r"(GLS: .*)"))

wns = [float(w) for w in re.findall(r"WNS\s+(-?[\d.]+)", sta)]
timing_ok = len(wns) == 2 and min(wns) >= 0
gls_ok = all("PASS" in read(f) for f in ("logs/1_gls_synth.log", "logs/8_gls_route.log"))
ok = (gls_ok and timing_ok and drt == "0" and magic == "0" and lvs.startswith("CLEAN")
      and ant_net == "0" and ant_pin == "0")
print("RESULT: " + ("DRC CLEAN, LVS CLEAN, ANTENNA CLEAN, TIMING MET" if ok else "NOT CLEAN -- see reports/"))
