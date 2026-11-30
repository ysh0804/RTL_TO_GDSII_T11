# G11 -- T11 Post-synthesis report (SKY130HD, 50 MHz)

Top module: `rtl/pipeline_top.v` -- the four pipeline registers chained as in the core
(IF/ID -> ID/EX -> EX/MEM -> MEM/WB, `mem_rf_wen = mem_ctrl[`C_RF_WEN]`). `pipe_monitor` is inside
`ifndef SYNTHESIS`, so it is simulated but not synthesised. The same top is used for the layout (README 6.4).

| Item | Setting |
|---|---|
| Library | sky130_fd_sc_hd, typical corner tt_025C_1v80 |
| Synthesis | Yosys 0.71, `asic/synth.tcl` |
| Constraints | `asic/constraint.sdc`: 20 ns clock (50 MHz), 4 ns input / output delay, 0.25 ns uncertainty |
| Timing / power | OpenSTA (OpenROAD), `asic/signoff/post_synth_sta.py` |
| Gate-level simulation | Icarus Verilog 12.0 + SKY130 cell models, `tb/tb_gls.v` |

All numbers below are produced by `cd asic && ./run_flow.sh` (summary in `asic/reports/0_signoff_summary.txt`).

## 1. Post-synthesis functional simulation -- PASS

`tb/tb_gls.v` instantiates the RTL `pipeline_top` and the synthesised netlist (`results/pipeline_top.syn.v`,
renamed `pipeline_top_gl`) side by side, drives both with the same random inputs for 5000 cycles (random
`en`, `flush` and `rst` on every stage) and compares all 438 output bits every cycle. Every flip-flop
drives an output, so every flip-flop is checked.
Run it on its own with `make gls` (or `make gls NETLIST=asic/results/pipeline_top.pnr.v`); it needs the
SKY130 cell models under `$PDK_ROOT`.

| Netlist | Cycles | Mismatches | Cycles with X | Result | Log |
|---|---|---|---|---|---|
| After synthesis | 5000 | 0 | 0 | **PASS** | `asic/logs/1_gls_synth.log` |
| After place and route | 5000 | 0 | 0 | **PASS** | `asic/logs/8_gls_route.log` |

The RTL itself passes the unit testbenches T11-1 to T11-5 (`make test`).

## 2. Post-synthesis timing analysis -- no setup or hold violations

Ideal clock, no wire parasitics (nothing is placed yet), typical corner.

| Check | Worst slack | TNS | Violating endpoints |
|---|---|---|---|
| Setup | **+10.98 ns** | 0 | 0 |
| Hold | **+0.27 ns** | 0 | 0 |
| `check_setup` (unclocked / unconstrained / loops) | -- | -- | none |

Worst setup path: `idex_en` (input, 4 ns) -> `and2` (the clock enable `en & ~(rst|flush)`, fan-out 92)
-> `edfxtp` DE pin, arrival 8.30 ns, required 19.28 ns. Worst hold path: a bubble flip-flop through its
own hold mux (`dfxtp -> mux2i -> nor2 -> dfxtp`). Reports: `asic/reports/1_post_synth_sta_{setup,hold}.rpt`.

Max slew / capacitance at this stage: the report lists 8 nets (`idex_en`, `exmem_en` and the six
enable/clear nets inside the registers) that each drive many flip-flop pins (up to 92) from one cell. Synthesis
does not build buffer trees for such nets; place and route does (`repair_design`), and after layout
there are **0** slew, capacitance or fanout violations. These are not timing (setup/hold) failures.
Report: `asic/reports/1_post_synth_drv.rpt`.

After layout (OpenRCX parasitics, propagated clock): setup +14.19 ns, hold +0.20 ns, TNS 0.

## 3. Power (typical corner, 1.80 V, 50 MHz)

Post-synthesis power uses the switching activity of the gate-level simulation above (VCD, 5000 random
cycles), so it is a worst case: the random test toggles every input almost every cycle.

| Group | Post-synthesis (sim activity) | Post-layout (default activity) |
|---|---|---|
| Sequential | 1.42 mW (90.4 %) | 0.99 mW (56.7 %) |
| Combinational | 0.15 mW (9.6 %) | 0.14 mW (7.8 %) |
| Clock tree | -- (ideal clock) | 0.62 mW (35.5 %) |
| **Total** | **1.57 mW** | **1.74 mW** |

Leakage is about 6-9 nW. Reports: `asic/reports/1_post_synth_power.rpt`, `asic/reports/6_power_tt.rpt`.

## 4. Utilization

After synthesis (`asic/reports/synth_stat.txt`, `synth_hier_stat.txt`):

| Register | Flip-flops | Other cells (before mapping) |
|---|---|---|
| pipe_if_id | 71 | 2 |
| pipe_id_ex | 161 | 2 |
| pipe_ex_mem | 136 | 2 |
| pipe_mem_wb | 70 | 3 |
| **pipeline_top** | **438** | 9 |

Mapped to sky130_fd_sc_hd: 870 cells, **14 006 um^2** (78.9 % of it flip-flops): 210 `dfxtp_1` (fields
cleared on a bubble), 228 `edfxtp_1` (held data fields, enable built into the flip-flop), 209 `mux2i_1`
+ 201 `nor2_1` (bubble clear), 22 small gates for the enables.

After layout (`asic/reports/6_final_area.rpt`):

| Item | Value |
|---|---|
| Sizing | relative, `FP_CORE_UTIL = 40`, `PL_TARGET_DENSITY = 0.45` |
| Die / core | 211.2 x 211.7 um (44 711 um^2) / 34 543 um^2 |
| Utilisation | 40 % target (synthesised cells / core); 55.1 % final with port buffers, clock tree and tap cells |
| Standard cells (no fill) | 2095 instances, 19 050 um^2 |
