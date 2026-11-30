#!/usr/bin/env python3
# verilog netlist (with power pins) -> spice, for netgen lvs
# taps and fillers have no devices so they are left out
# usage: v2spice.py <netlist.v> <cells.spice> <top> <out.spice>
import re
import sys

vfile, cellspice, top, out = sys.argv[1:5]

pins = {}
txt = open(cellspice).read().replace("\n+", " ")
for m in re.finditer(r"^\.subckt\s+(\S+)\s+([^\n]*)", txt, re.M | re.I):
    pins[m.group(1)] = [p for p in m.group(2).split() if "=" not in p]

v = open(vfile).read()
v = re.sub(r"//[^\n]*", "", v)
v = re.sub(r"/\*.*?\*/", "", v, flags=re.S)
body = v[v.index(f"module {top}"):v.index("endmodule")]

ports = []
for m in re.finditer(r"^\s*(input|output|inout)\s*(\[(\d+):(\d+)\])?\s*([\w\\\[\]\.$]+)\s*;", body, re.M):
    name = m.group(5)
    if m.group(2):
        hi, lo = int(m.group(3)), int(m.group(4))
        step = -1 if hi >= lo else 1
        ports += [f"{name}[{i}]" for i in range(hi, lo + step, step)]
    else:
        ports.append(name)

skip = re.compile(r"sky130_fd_sc_hd__(tapvpwrvgnd_1|fill_\d+)$")
lines = []
nc = 0
for m in re.finditer(r"^\s*(sky130_\w+)\s+(\\?\S+)\s*\((.*?)\)\s*;", body, re.M | re.S):
    cell, inst, conns = m.group(1), m.group(2).lstrip("\\"), m.group(3)
    if skip.match(cell):
        continue
    cmap = {}
    for c in re.finditer(r"\.(\w+)\s*\(\s*([^)]*?)\s*\)", conns):
        cmap[c.group(1)] = c.group(2).lstrip("\\").strip()
    if cell not in pins:
        sys.exit(f"no SPICE subckt for {cell}")
    nets = []
    for p in pins[cell]:
        n = cmap.get(p, "")
        if not n:
            nc += 1
            n = f"__nc{nc}"
        nets.append(n)
    lines.append(f"X{inst} {' '.join(nets)} {cell}")

with open(out, "w") as f:
    f.write(f"* {top}: generated from {vfile} for LVS\n")
    f.write(f".subckt {top} {' '.join(ports)}\n")
    f.write("\n".join(lines) + "\n.ends\n")
print(f"v2spice: {len(lines)} instances, {len(ports)} ports, {nc} unconnected pins")
