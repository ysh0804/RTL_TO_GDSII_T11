yosys -import

set lib $::env(LIB)
set dont_use {}
foreach c $::env(DONT_USE) {
    lappend dont_use -dont_use $c
}

read_liberty -lib $lib
read_verilog -I../include ../rtl/pipe_if_id.v ../rtl/pipe_id_ex.v ../rtl/pipe_ex_mem.v ../rtl/pipe_mem_wb.v ../rtl/pipeline_top.v
hierarchy -check -top pipeline_top
synth -top pipeline_top

# ff count per register, before flatten
tee -o reports/synth_hier_stat.txt stat

flatten
opt -purge
dfflibmap -liberty $lib {*}$dont_use
opt
abc -D 20000 -liberty $lib {*}$dont_use
opt_clean -purge
hilomap -singleton -hicell sky130_fd_sc_hd__conb_1 HI -locell sky130_fd_sc_hd__conb_1 LO
setundef -zero
splitnets
insbuf -buf sky130_fd_sc_hd__buf_4 A X
opt_clean -purge
check -assert

tee -o reports/synth_stat.txt stat -liberty $lib
write_verilog -noattr -noexpr -nohex -nodec results/pipeline_top.syn.v
