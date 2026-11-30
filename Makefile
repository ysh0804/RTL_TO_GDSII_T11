# G11 - T11 pipeline registers and pipeline monitor
# make test | test_disasm | lint | gls | synth | waves | asic | clean

IVERILOG ?= iverilog
VVP ?= vvp
VERILATOR ?= verilator
YOSYS ?= yosys
PDK_ROOT ?= /opt/pdk/sky130

REGS = pipe_if_id pipe_id_ex pipe_ex_mem pipe_mem_wb
SIMDIR = sim

.PHONY: test test_disasm lint gls synth waves asic clean

test: $(addprefix test_,$(REGS)) test_pipe_monitor
	@echo "== all unit tests done =="

$(SIMDIR):
	mkdir -p $(SIMDIR)

test_%: tb/tb_%.v rtl/%.v | $(SIMDIR)
	@echo "== $*"
	$(IVERILOG) -g2005 -I include -o $(SIMDIR)/$*.vvp tb/tb_$*.v rtl/$*.v
	$(VVP) -n $(SIMDIR)/$*.vvp | tee $(SIMDIR)/$*.out | grep -E "^(PASS|FAIL)"
	@tail -n 2 $(SIMDIR)/$*.out | grep -q "^PASS" || (echo "$* FAILED" && false)

# the monitor tb reads its golden log from tb/
test_pipe_monitor: tb/tb_pipe_monitor.v rtl/pipe_monitor.v | $(SIMDIR)
	@echo "== pipe_monitor"
	$(IVERILOG) -g2005 -I include -o $(SIMDIR)/pipe_monitor.vvp tb/tb_pipe_monitor.v rtl/pipe_monitor.v
	cd tb && $(VVP) -n ../$(SIMDIR)/pipe_monitor.vvp | tee ../$(SIMDIR)/pipe_monitor.out | grep -E "^(PASS|FAIL)"
	@tail -n 2 $(SIMDIR)/pipe_monitor.out | grep -q "^PASS" || (echo "pipe_monitor FAILED" && false)

test_disasm: | $(SIMDIR)
	@echo "== pipe_monitor with rv16_disasm"
	$(IVERILOG) -g2005 -I include -DRV16_DISASM -o $(SIMDIR)/pipe_monitor_disasm.vvp \
		tb/tb_pipe_monitor.v rtl/pipe_monitor.v tb/sim_models/rv16_disasm.v
	cd tb && $(VVP) -n ../$(SIMDIR)/pipe_monitor_disasm.vvp | grep -E "^(PASS|FAIL)"

lint:
	@for m in $(REGS) pipe_monitor; do \
		echo "verilator lint $$m"; \
		$(VERILATOR) --lint-only -Wall -Iinclude rtl/$$m.v --top-module $$m || exit 1; \
	done
	$(VERILATOR) --lint-only -Wall -Iinclude rtl/pipeline_top.v rtl/pipe_monitor.v \
		$(addprefix rtl/,$(addsuffix .v,$(REGS))) --top-module pipeline_top
	@echo "lint clean"

# post-synthesis sim: pipeline_top_gl is the synthesised netlist with the module renamed
NETLIST ?= asic/results/pipeline_top.syn.v
MODELS = $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog

gls: | $(SIMDIR)
	sed 's/^module pipeline_top/module pipeline_top_gl/' $(NETLIST) > $(SIMDIR)/pipeline_top_gl.v
	$(IVERILOG) -g2005 -DFUNCTIONAL -DUNIT_DELAY=#0.1 -DSYNTHESIS -I include -o $(SIMDIR)/gls.vvp \
		tb/tb_gls.v $(SIMDIR)/pipeline_top_gl.v rtl/pipeline_top.v $(addprefix rtl/,$(addsuffix .v,$(REGS))) \
		$(MODELS)/primitives.v $(MODELS)/sky130_fd_sc_hd.v
	$(VVP) -n $(SIMDIR)/gls.vvp | grep -E "^(GLS|PASS|FAIL)"

synth:
	cd syn && $(YOSYS) -q -l yosys_fpga.log -s yosys_fpga.ys

waves:
	gtkwave tb_pipe_id_ex.vcd doc/G11_wave.gtkw

asic:
	cd asic && ./run_flow.sh

clean:
	rm -rf $(SIMDIR) *.vcd pipe.log tb/*.vcd tb/pipe.log
