# G11 -- T11 Pipeline registers and pipeline monitor
Members : <name, roll no.> · <name, roll no.> · <name, roll no.> · <name, roll no.>          Module owner for integration questions : <name>


## 1. Files
```
include/rv16_defs.vh         shared header, copied unchanged from Appendix A (owned by the coordinator)
rtl/pipe_if_id.v             IF/ID register   (71 FFs)
rtl/pipe_id_ex.v             ID/EX register   (161 FFs)
rtl/pipe_ex_mem.v            EX/MEM register  (136 FFs)
rtl/pipe_mem_wb.v            MEM/WB register  (70 FFs), with the bus-freeze rule
rtl/pipe_monitor.v           SIMULATION ONLY cycle-by-cycle pipeline printer -> pipe.log (not in any synthesis list)
rtl/pipeline_top.v           top module: the four registers chained IF/ID -> ID/EX -> EX/MEM -> MEM/WB (+ monitor in simulation)
tb/tb_pipe_if_id.v           self-checking unit testbench (T11-1, T11-2, T11-4)
tb/tb_pipe_id_ex.v           self-checking unit testbench (T11-1 = task-sheet timing diagram, T11-2, T11-4)
tb/tb_pipe_ex_mem.v          self-checking unit testbench (T11-1, T11-2, T11-4)
tb/tb_pipe_mem_wb.v          self-checking unit testbench (T11-1..T11-4, incl. T11-3 freeze rule)
tb/tb_pipe_monitor.v         self-checking T11-5: scripted 12-cycle sequence vs. golden log
tb/golden_pipe.log           golden log, hex mode (no disassembler)
tb/golden_pipe_disasm.log    golden log, with a disassembler (+define+RV16_DISASM)
tb/tb_gls.v                  gate-level check: synthesised / routed netlist of pipeline_top vs. RTL, 5000 random cycles
tb/sim_models/rv16_disasm.v  TEMPORARY stand-in disassembler so the monitor can be tested before G03 delivers
                             (same ports as the T03 sheet). G24 must use G03's rtl/rv16_disasm.v, not this file.
Makefile                     make test | test_disasm | lint | synth | waves | clean
syn/yosys_fpga.ys            out-of-context FPGA synthesis (Yosys, UltraScale+ and 7-series) -> syn/rpt_*.txt
syn/vivado_ooc.tcl           the same in Vivado, OOC, 50 MHz clock -> LUT/FF/WNS per register
asic/                        RTL-to-GDSII on SKY130HD (see section 6.4): flow scripts, GDS, DEF, netlists, reports, logs
doc/G11_wave.png             waveform screenshot (GTKWave) of the task-sheet timing diagram
doc/G11_synthesis_report.md  post-synthesis report: gate-level simulation, timing, power, utilisation
doc/G11_layout_full.png      final routed layout (met1-met5), doc/G11_layout_zoom.png: 40 x 40 um detail
```

## 2. Ports
Exactly as in the task sheet; everything is implemented. All four registers have `clk, rst, en, flush` (1 bit, in).
Port names are `<stage>_<field>`: inputs carry the earlier stage, outputs the later stage (Section 7.3).

| Register | Field | Dir | Width | Description |
|---|---|---|---|---|
| pipe_if_id `if_*` -> `id_*` | valid, pc, inst | in/out | 1, 16, 32 | |
| | pred_taken | in/out | 1 | |
| | exc / exc_cause / exc_tval | in/out | 1/4/16 | |
| pipe_id_ex `id_*` -> `ex_*` | valid, pc, inst, pred_taken | in/out | 1, 16, 32, 1 | |
| | ctrl | in/out | 30 | bundle from control (`CTRL_W) |
| | imm | in/out | 16 | |
| | rs1_data, rs2_data | in/out | 16 each | register-file read values |
| | rs1, rs2, rd | in/out | 4 each | register indices |
| | exc / exc_cause / exc_tval | in/out | 1/4/16 | |
| pipe_ex_mem `ex_*` -> `mem_*` | valid, pc, inst | in/out | 1, 16, 32 | |
| | ctrl | in/out | 30 | |
| | result | in/out | 16 | ex_result |
| | store_data | in/out | 16 | ex_store_data |
| | rd | in/out | 4 | |
| | exc / exc_cause / exc_tval | in/out | 1/4/16 | merged EX exception |
| pipe_mem_wb `mem_*` -> `wb_*` | valid, pc, inst | in/out | 1, 16, 32 | |
| | rd | in/out | 4 | |
| | rf_wen | in/out | 1 | mem_ctrl[`C_RF_WEN] |
| | wdata | in/out | 16 | from wb_mux (T13) |

**pipe_monitor** (parameters `LOGFILE = "pipe.log"`, `VERBOSE = 0`)

| Port | Dir | Width | Description |
|---|---|---|---|
| clk, rst | in | 1 | |
| if_pc | in | 16 | |
| id_valid, id_pc, id_inst (and the same for ex_, mem_, wb_) | in | 1, 16, 32 | |
| load_use, md_stall, mem_stall | in | 1 each | |
| ex_redirect, trap_take, mret_take | in | 1 each | |

## 3. Design
```
            rst | flush ----------------------------+
                                                    v
  <earlier>_valid/inst/ctrl/rd/exc/pred_taken -->[ sync-reset FF, CE = en ]--> <later>_*   bubble value on rst|flush
  <earlier>_pc/imm/data/indices/cause/tval ----->[ FF, CE = en & ~(rst|flush) ]--> <later>_*   hold on rst|flush
  MEM/WB only: wb_valid <= (rst|flush) ? 0 : en ? mem_valid : 0          (freeze rule)
```
* **One rule for all four registers:** `if (rst | flush) bubble; else if (en) load; else hold`. Flush therefore beats
  enable, and `rst` produces exactly the same bubble as `flush`.
* **Bubble = side-effect fields only.** `valid`, `ctrl`, `exc`, `rd`, `rf_wen` are cleared and `inst` becomes
  `` `NOP_INST``. We also clear `pred_taken` (IF/ID and ID/EX): it is a control bit, and a stale prediction on a bubble
  could otherwise look like a branch to the branch unit. All pure data fields (pc, imm, rs*_data, rs1/rs2, result,
  store_data, wdata, exc_cause, exc_tval) are *held* on a bubble, as allowed by the sheet. This removes the reset/clear
  logic from 2/3 of the flip-flops; they only see a clock enable. Consequence: those fields are X after power-up until
  the first load, which is harmless because `valid=0` and `ctrl=0` gate every use (the monitor prints `---- bubble`).
* **MEM/WB freeze (Section 7.5).** During a bus wait (`en=0`) MEM/WB keeps *all* data, including `rf_wen`, `rd` and
  `wdata`, because the frozen EX instruction may still be taking a forwarded operand from WB. Only `wb_valid` is cleared
  at the first held edge, so the instruction is retired, counted (minstret) and traced exactly once. Re-writing the same
  value into the register file during the freeze is harmless.
* **Logic content.** Per register, the FPGA mapping is the flip-flops plus one LUT2 (`rst|flush`, drives the synchronous
  reset/set of the bubble fields) and one LUT3 (`en & ~(rst|flush)`, clock enable of the held fields); MEM/WB has one
  more LUT3 for its valid bit. `NOP_INST = 0x00000013` maps to 3 set-type flip-flops (FDSE) and the rest reset-type
  (FDRE). There is no other logic -- see section 6.1.
* **pipe_monitor** is behavioural and `$fopen/$fwrite` based (simulation only, not in any synthesis list). It samples on
  the rising edge that *ends* each cycle (before any register update), so a line shows what each stage held during that
  cycle. The text of each stage comes from `rv16_disasm` when compiled with `+define+RV16_DISASM`, otherwise it prints
  the 8-digit hex word, as the sheet requires before T03's disassembler exists.

## 4. Verification
```
make test        ->  PASS (x5: pipe_if_id, pipe_id_ex, pipe_ex_mem, pipe_mem_wb, pipe_monitor)
make test_disasm ->  PASS (pipe_monitor with a disassembler, golden_pipe_disasm.log)
make lint        ->  verilator --lint-only -Wall: no warnings on any RTL file
```
Each register testbench packs all inputs into one vector `in` and all outputs into one vector `out` (same field
order), so every check compares every output bit with `!==`. The first mismatch prints `FAIL: <test>` and stops;
otherwise the last line is `PASS`. Stimulus is applied 1 ns after the rising edge. Test
words: A has pc 0010, B has pc 0014.

| Test ID | What it checks | Result |
|---|---|---|
| T11-1 | rst gives a bubble; load A; hold (en=0); flush -> bubble; load B; **flush beats en** (en=1, flush=1 -> bubble, A not loaded); **rst beats en**. In pipe_id_ex this sequence is also the task-sheet timing diagram (load 0010, hold, flush, load 0014) | PASS (x4) |
| T11-2 | Load all ones, flush, then every bubble field by name: valid, ctrl, exc, rd, rf_wen, pred_taken = 0, inst = NOP | PASS (x4) |
| T11-3 | MEM/WB only: load A, en=0 for 3 cycles -> data held, valid 0 from the first held cycle; en=1 then loads B | PASS |
| T11-4 | Walking one over every input bit (71/161/136/70 bits): the output equals the input (no swapped or missing wires) | PASS (x4) |
| T11-5 | pipe_monitor on a scripted 12-cycle sequence (LU, MS, MD, BR, TR and all six events at once) -> pipe.log identical to `tb/golden_pipe.log`, 12 lines | PASS |

The golden log was written by hand from the script. Sensitivity was checked with deliberate RTL bugs (rd not cleared on
a bubble, two swapped imm bits, MEM/WB valid not cleared on freeze, en beating flush, wrong NOP word): every one gives
`FAIL`.

Waveform: `doc/G11_wave.png` (tb_pipe_id_ex, T11-1 section) matches the task-sheet diagram: `ex_pc` = 0010 in cycles 2-3
(hold), `ex_valid`=0 and `ex_ctrl`=0, `ex_inst`=NOP in cycle 4 (pc keeps its old value, the "–" of the diagram), and
0014 / ctrl(0014) in cycle 5. Reproduce with `make test && make waves`.

![waveform](G11_wave.png)

## 5. Synthesis (out of context, 50 MHz)
Run with `make synth` (Yosys `synth_xilinx -noiopad -noclkbuf`, i.e. out-of-context). The numbers are identical for
`-family xcup` (ZCU104, XCZU7EV) and `-family xc7` (Basys 3, the board named in the README template).

| Register | LUT | FF | LUTRAM | BRAM | DSP | worst path (ns) | path description |
|---|---|---|---|---|---|---|---|
| pipe_if_id  | 2 | 71  (68 FDRE + 3 FDSE) | 0 | 0 | 0 | see below | `rst`/`flush`/`en` -> 1 LUT -> FF R/CE |
| pipe_id_ex  | 2 | 161 (158 FDRE + 3 FDSE) | 0 | 0 | 0 | see below | same |
| pipe_ex_mem | 2 | 136 (133 FDRE + 3 FDSE) | 0 | 0 | 0 | see below | same |
| pipe_mem_wb | 3 | 70  (67 FDRE + 3 FDSE) | 0 | 0 | 0 | see below | same |

**Worst path at 50 MHz.** These blocks contain no register-to-register logic: every timing path is
*input port -> one LUT (rst|flush, or the clock enable) -> flip-flop R/CE pin*, or *flip-flop -> output port* (logic
depth 1, Yosys `ltp`). The timing number we measured is from the SKY130 sign-off of the same RTL (section 6.4): the
worst path is exmem_en -> input buffer (fan-out 69) -> and2_4 (fan-out 68) -> edfxtp DE, slack +14.19 ns at 20 ns with
4 ns I/O delays (typical corner); +10.98 ns right after synthesis (`doc/G11_synthesis_report.md`). Vivado was not
available in our environment; `syn/vivado_ooc.tcl` produces the Vivado LUT/FF counts and WNS per register for the
ZCU104 part (or `-tclargs xc7a35tcpg236-1` for Basys 3) -- paste its `RESULT` lines here before submission.

## 6. Task-specific items
### 6.1 Flip-flop count of each register (sheet: "no logic other than the enable/flush multiplexers")
| Register | Sum of field widths | FFs after synthesis | Other logic |
|---|---|---|---|
| pipe_if_id  | 1+16+32+1+1+4+16 = 71 | 71 | 1 LUT2 (rst\|flush), 1 LUT3 (en & ~(rst\|flush)) |
| pipe_id_ex  | 1+16+32+1+30+16+16+16+4+4+4+1+4+16 = 161 | 161 | same |
| pipe_ex_mem | 1+16+32+30+16+16+4+1+4+16 = 136 | 136 | same |
| pipe_mem_wb | 1+16+32+4+1+16 = 70 | 70 | same + 1 LUT3 for the freeze rule on wb_valid |
| **total** | **438** | **438** | |

In SKY130 the same RTL maps to 228 `edfxtp_1` (flip-flops with a built-in enable mux, for the held data fields) and
210 `dfxtp_1` + `mux2i`/`nor2` (synchronous bubble clear on the side-effect fields).

### 6.2 How to read pipe.log (for all groups)
```
c000004 IF 000c | ID 0008 add x6,x5,x1 | EX 0004 lh x5,0(x2) | MEM 0000 addi x1,x0,5 | WB ---- bubble | LU
c000005 IF 000c | ID 0008 add x6,x5,x1 | EX ---- bubble | MEM 0004 lh x5,0(x2) | WB 0000 addi x1,x0,5 | MS
c000006 IF 000c | ID 0008 add x6,x5,x1 | EX ---- bubble | MEM 0004 lh x5,0(x2) | WB ---- bubble | -
```
* One line per clock cycle, written to `pipe.log` (parameter `LOGFILE`). Nothing goes to the console unless `VERBOSE=1`.
  No line is written while `rst=1`.
* `cNNNNNN` is the cycle number in **decimal**; `c000001` is the first cycle after reset is released.
* A line shows what every stage held **during** that cycle (sampled at the rising edge that ends it). The effect of the
  events on that line therefore appears on the **next** line.
* `IF pppp` is the fetch PC. Every other stage prints `pppp <instruction>` for a valid instruction or `---- bubble` when
  its valid bit is 0. PCs and hex words are lowercase hex.
* The instruction is disassembled by `rv16_disasm` (T03) when the simulation is compiled with `+define+RV16_DISASM`
  and the disassembler source; otherwise its 8-digit hex word is printed (e.g. `ID 0008 00128333`).
* The last field lists the active events in this fixed order: `LU` load-use, `MD` M-unit stall, `MS` bus freeze,
  `BR` EX redirect, `TR` trap taken, `MR` MRET taken; `-` when none is active.

What to look for, using the lines above (the T11-5 script, `tb/golden_pipe_disasm.log`):
* **LU** (c4): `lh x5` in EX and `add x6,x5,..` in ID. Next line: IF and ID unchanged (held), EX is a bubble.
* **MS** (c5): the load waits for the bus in MEM. Next line: everything identical, but WB shows `---- bubble` -- that is
  the MEM/WB freeze rule (data held, valid cleared, `addi` retired only once).
* **MD** (c8): the M-unit is busy in EX. Next line: IF/ID/EX unchanged, a bubble enters MEM.
* **BR** (c10): a taken branch in EX. Next line: IF shows the target (0040), ID and EX are bubbles.
* **TR** (c11): a trap in MEM. Next line: IF shows mtvec, all four stages are bubbles.
* A stage that shows the same pc for several lines is stalled; a bubble that never leaves means a missing enable.

Usage in a testbench (G24 `tb_soc`):
```verilog
pipe_monitor #(.LOGFILE("pipe.log"), .VERBOSE(0)) u_mon (
  .clk(clk), .rst(rst), .if_pc(if_pc),
  .id_valid(id_valid),   .id_pc(id_pc),   .id_inst(id_inst),
  .ex_valid(ex_valid),   .ex_pc(ex_pc),   .ex_inst(ex_inst),
  .mem_valid(mem_valid), .mem_pc(mem_pc), .mem_inst(mem_inst),
  .wb_valid(wb_valid),   .wb_pc(wb_pc),   .wb_inst(wb_inst),
  .load_use(load_use), .md_stall(md_stall), .mem_stall(mem_stall),
  .ex_redirect(ex_redirect), .trap_take(trap_take), .mret_take(mret_take));
```
compile with `iverilog -g2005 -I include -DRV16_DISASM ... rtl/pipe_monitor.v rtl/rv16_disasm.v`.

### 6.3 Integration notes (G12, G24)
* Enables/flushes come only from the hazard unit (T12) and must follow the Section 7.5 table; the registers implement
  "flush beats enable" themselves, so G12 may assert both in the same cycle (e.g. ex_redirect with md_stall).
* For a bus freeze G12 drives MEM/WB `en=0`, `flush=0`; the register clears `wb_valid` by itself. `instret_inc = wb_valid`
  then counts the instruction once.
* `mem_rf_wen` for pipe_mem_wb is `mem_ctrl[`C_RF_WEN]` (glue in rv16_core, as in the T24 table).

### 6.4 Final outcome: RTL-to-GDSII on SKY130 -- DRC-clean layout
The four registers (the synthesizable part of T11) were hardened as one block, `rtl/pipeline_top.v`, which chains
them as in the core (686 signal pins; `pipe_monitor` is left out of synthesis by `ifndef SYNTHESIS`). The post-synthesis
checks (gate-level simulation, timing, power, utilisation) are in `doc/G11_synthesis_report.md`. Flow, following the course RTL-to-GDSII manual (Yosys -> OpenROAD -> layout -> sign-off):

| Step | Tool | Script |
|---|---|---|
| Synthesis to sky130_fd_sc_hd (tt, 25 C, 1.80 V) | Yosys 0.71 | `asic/synth.tcl` |
| Floorplan (relative sizing, 40 % core utilisation), tapcells, PDN (met1 rails, met4/met5 straps), IO pins met2/met3, port buffering, placement, CTS, repair_design/repair_timing, global + detailed routing, antenna diodes, fillers, OpenRCX extraction | OpenROAD (PyPI wheel `openroad`) | `asic/flow.tcl`, driver `asic/or.py` |
| GDSII stream-out (DEF + cell GDS) | KLayout def2stream (ORFS) | `asic/run_flow.sh` |
| DRC, full rule deck | Magic 8.3.678, `drc(full)` style | `asic/signoff/magic_drc.tcl` |
| LVS | Magic extraction + Netgen 1.5.133, PDK setup | `asic/signoff/magic_ext.tcl`, `netgen_lvs.tcl` |
| Sign-off STA, typical corner (tt, 25 C, 1.80 V) | OpenSTA (in OpenROAD) + SPEF | `asic/signoff/sta_corner.py` |

Constraints (`asic/constraint.sdc`): 20 ns clock (50 MHz), 0.25 ns uncertainty, 4 ns input and output delay on
every port, input driver `buf_2`, 20 fF output load. Floorplan: `FP_SIZING = relative`, `FP_CORE_UTIL = 40`,
`PL_TARGET_DENSITY = 0.45` (OpenLane 2 settings in `asic/config.json`; our scripts do the same: `CORE_UTIL` in
`or.py`, `-density 0.45` in `flow.tcl`). One command reproduces everything: `cd asic && ./run_flow.sh`.

**Results** (`asic/reports/0_signoff_summary.txt`)

| Check | Result |
|---|---|
| Detailed-route DRC (TritonRoute) | **0** |
| Antenna violations (nets / pins) | **0 / 0** (5 antenna diodes inserted) |
| Magic DRC, full sky130A rules | **0** |
| LVS (layout vs. post-route netlist) | **clean** -- circuits match uniquely, 1640 cell instances |
| Setup WNS at 50 MHz, typical corner | +14.19 ns, TNS 0 |
| Hold WNS, typical corner | +0.20 ns, TNS 0 |
| Gate-level simulation, synthesised and routed netlist vs. RTL, 5000 random cycles each | 0 mismatches, no X |
| Max slew / cap / fanout violations | 0 |
| Die / core | 211.2 x 211.7 um = 44 711 um^2 / 34 543 um^2 |
| Core utilisation | 40 % target (synthesised cells 14 006 um^2); 55.1 % final, after port buffers, CTS, taps and diodes |
| Standard cells (no fill) | 2095 instances, 19 050 um^2 |
| Flip-flops | 438 (equal to the RTL field widths) |
| Clock tree | insertion delay ~0.54 ns (tt) |
| Power (tt, default activity) | 1.74 mW (57 % sequential, 36 % clock) |

40 % worked on the first try, so no reduction was needed (final value: 40 %). Two cells were excluded from the flow on purpose: `sky130_fd_sc_hd__buf_16` (Magic flags
licon.8a inside the library cell itself; the first run had 10 such markers, all inside buf_16 instances) and the ORFS
dont-use list.

![layout](G11_layout_full.png)

Files: `asic/results/pipeline_top.gds` (final layout), `.def`, `.pnr.v` / `.pnr_pwr.v` (netlists), `.spef`;
reports in `asic/reports/`, full logs in `asic/logs/`.

Reproducibility record

| Item | Record |
|---|---|
| OS | Ubuntu 24.04.5 LTS |
| Simulator | Icarus Verilog 12.0, Verilator 5.020 (lint) |
| Yosys | 0.71 (ASIC and FPGA synthesis) |
| OpenROAD | Python wheel `openroad` 0.0.1 from PyPI (OpenROAD 2025) |
| Magic / KLayout / Netgen | 8.3.678 / 0.30.14 (Python, GDS) / 1.5.133 |
| PDK | sky130A, open_pdks 0fe599b2afb6708d281543108caf8310912f54af (sky130_fd_sc_hd 2a8fc299) |
| Platform files | OpenROAD-flow-scripts `flow/platforms/sky130hd`, commit 8ba54e72 |

## 7. Known issues
* Vivado has not been run (not available to us); the FPGA table is from Yosys. Run `syn/vivado_ooc.tcl` and replace the
  table if the numbers differ.
* Held data fields are X after reset until the first `en`. This is intended (sheet: "other data fields may keep their old
  value"); downstream logic must qualify them with `valid` / `ctrl`, as it already must for bubbles.
* `tb/tb_gls.v                  gate-level check: synthesised / routed netlist of pipeline_top vs. RTL, 5000 random cycles
tb/sim_models/rv16_disasm.v` is our temporary stand-in for G03's disassembler; it checks legality only coarsely.
* With `iverilog -Wall`, Icarus warns that the RTL inherits the testbench `timescale`; harmless (the RTL has no delays).
* While writing the stand-in disassembler we noticed that the `imm_B` formula in Section 6.3 is 15 bits wide
  (`{3{inst[31]}}` plus 12 bits); it needs `{4{inst[31]}}` (or `inst[31]` as bit 12). Reported to the coordinator; it
  affects T05, not T11.
* The README template says "Basys 3" while the handbook names the ZCU104 as target board; Section 5 gives both.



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


