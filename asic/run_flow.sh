#!/usr/bin/env bash
# G11 pipeline_top: synthesis -> post-synthesis checks -> place and route -> gds -> drc -> lvs -> sta
# needs yosys, iverilog, magic, netgen and python3 with openroad + klayout (pip)
set -euo pipefail
cd "$(dirname "$0")"

: "${PLATFORM_DIR:=/opt/orfs/flow/platforms/sky130hd}"
: "${PDK_ROOT:=/opt/pdk/sky130}"
: "${ORFS_UTIL:=/opt/orfs/flow/util}"
: "${YOSYS:=yosys}"
: "${MAGIC:=magic}"
: "${NETGEN:=netgen-lvs}"

export PLATFORM_DIR PDK_ROOT
export RCX_RULES=$PDK_ROOT/sky130A/libs.tech/openlane/rules.openrcx.sky130A.nom.calibre
export LIB=$PLATFORM_DIR/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
export DONT_USE="$(cat platform/dont_use.txt)"

MODELS=$PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/verilog
MRC=$PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc

mkdir -p results reports logs results/ext gls

# gate level sim: gls <netlist> <log> [vcd]
gls() {
    sed 's/^module pipeline_top/module pipeline_top_gl/' "$1" > gls/pipeline_top_gl.v
    iverilog -g2005 -DFUNCTIONAL -DUNIT_DELAY=#0.1 -DSYNTHESIS -I ../include -o gls/gls.vvp \
        ${3:+-DGLS_VCD=\"$3\"} ../tb/tb_gls.v gls/pipeline_top_gl.v ../rtl/pipeline_top.v \
        ../rtl/pipe_if_id.v ../rtl/pipe_id_ex.v ../rtl/pipe_ex_mem.v ../rtl/pipe_mem_wb.v \
        $MODELS/primitives.v $MODELS/sky130_fd_sc_hd.v > "$2" 2>&1
    vvp -n gls/gls.vvp ${3:++vcd} >> "$2" 2>&1
}

echo "[1] synthesis"
$YOSYS -q -l logs/1_synth.log -c synth.tcl

echo "[1] post-synthesis sim, sta, power"
gls results/pipeline_top.syn.v logs/1_gls_synth.log results/gls_synth.vcd
python3 signoff/post_synth_sta.py > logs/1_sta_synth.log 2>&1
rm -f results/gls_synth.vcd

echo "[2] place and route"
python3 or.py flow.tcl > logs/2_pnr.log 2>&1

echo "[3] gds"
sed "s#<lef-files>sky130_fd_sc_hd.tlef</lef-files>#<lef-files>$PLATFORM_DIR/lef/sky130_fd_sc_hd.tlef</lef-files>#; \
     s#<lef-files>sky130_fd_sc_hd_merged.lef</lef-files>#<lef-files>$PLATFORM_DIR/lef/sky130_fd_sc_hd_merged.lef</lef-files>#" \
    platform/sky130hd.lyt > results/sky130hd_abs.lyt
python3 $ORFS_UTIL/def2stream.py --design-name pipeline_top --in-def results/pipeline_top.def \
    --in-files "$PLATFORM_DIR/gds/sky130_fd_sc_hd.gds" --out-file results/pipeline_top.gds \
    --tech-file results/sky130hd_abs.lyt > logs/3_gds.log 2>&1

echo "[4] drc"
$MAGIC -dnull -noconsole -rcfile $MRC signoff/magic_drc.tcl > logs/4_magic_drc.log 2>&1

echo "[5] lvs"
$MAGIC -dnull -noconsole -rcfile $MRC signoff/magic_ext.tcl > logs/5_magic_ext.log 2>&1
mv -f ./*.ext results/ext/ 2>/dev/null || true
python3 signoff/v2spice.py results/pipeline_top.pnr_pwr.v \
    $PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/spice/sky130_fd_sc_hd.spice \
    pipeline_top results/pipeline_top.sch.spice
$NETGEN -batch source signoff/netgen_lvs.tcl > logs/6_lvs.log 2>&1

echo "[6] sta, layout pictures"
python3 signoff/sta_corner.py tt > logs/7_sta_tt.log 2>&1
python3 signoff/render_layout.py results/pipeline_top.gds $PLATFORM_DIR/sky130hd.lyp results/layout_full.png > /dev/null
python3 signoff/render_layout.py results/pipeline_top.gds $PLATFORM_DIR/sky130hd.lyp results/layout_zoom.png 14 160 54 200 > /dev/null

echo "[7] gate level sim of the routed netlist"
gls results/pipeline_top.pnr.v logs/8_gls_route.log

python3 signoff/summary.py | tee reports/0_signoff_summary.txt
