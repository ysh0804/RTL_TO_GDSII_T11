`default_nettype none
`timescale 1ns/1ps
`include "rv16_defs.vh"
module tb_pipe_monitor;
`ifdef RV16_DISASM
    localparam GOLDEN = "golden_pipe_disasm.log";
`else
    localparam GOLDEN = "golden_pipe.log";
`endif

    reg clk = 0, rst = 1;
    always #10 clk = ~clk;

    reg [15:0] if_pc = 0;
    reg        id_valid = 0, ex_valid = 0, mem_valid = 0, wb_valid = 0;
    reg [15:0] id_pc = 0, ex_pc = 0, mem_pc = 0, wb_pc = 0;
    reg [31:0] id_inst = 0, ex_inst = 0, mem_inst = 0, wb_inst = 0;
    reg        load_use = 0, md_stall = 0, mem_stall = 0;
    reg        ex_redirect = 0, trap_take = 0, mret_take = 0;

    pipe_monitor #(.LOGFILE("pipe.log"), .VERBOSE(0)) dut (
        .clk(clk), .rst(rst), .if_pc(if_pc),
        .id_valid(id_valid),   .id_pc(id_pc),   .id_inst(id_inst),
        .ex_valid(ex_valid),   .ex_pc(ex_pc),   .ex_inst(ex_inst),
        .mem_valid(mem_valid), .mem_pc(mem_pc), .mem_inst(mem_inst),
        .wb_valid(wb_valid),   .wb_pc(wb_pc),   .wb_inst(wb_inst),
        .load_use(load_use), .md_stall(md_stall), .mem_stall(mem_stall),
        .ex_redirect(ex_redirect), .trap_take(trap_take), .mret_take(mret_take)
    );

    localparam [31:0] ADDI = 32'h00500093, LH  = 32'h00011283, ADD = 32'h00128333,
                      MUL  = 32'h021303b3, BEQ = 32'h02000863, SH  = 32'h00611123;

    localparam [48:0] BUB = 49'd0;
    function [48:0] st(input [15:0] pc, input [31:0] w); st = {1'b1, pc, w}; endfunction

    task cycle(input [15:0] pc, input [48:0] id, ex, mem, wb, input [5:0] ev);
        begin
            if_pc = pc;
            {id_valid,  id_pc,  id_inst}  = id;
            {ex_valid,  ex_pc,  ex_inst}  = ex;
            {mem_valid, mem_pc, mem_inst} = mem;
            {wb_valid,  wb_pc,  wb_inst}  = wb;
            {load_use, md_stall, mem_stall, ex_redirect, trap_take, mret_take} = ev;
            @(posedge clk); #1;
        end
    endtask

    integer fa, fb, na, nb;
    reg [8*256-1:0] got, want;

    initial begin
        $dumpfile("tb_pipe_monitor.vcd");
        $dumpvars(0, tb_pipe_monitor);

        @(posedge clk); #1;
        rst = 0;
        cycle(16'h0000, BUB,               BUB,               BUB,               BUB,               6'b000000);
        cycle(16'h0004, st(16'h0000,ADDI), BUB,               BUB,               BUB,               6'b000000);
        cycle(16'h0008, st(16'h0004,LH),   st(16'h0000,ADDI), BUB,               BUB,               6'b000000);
        cycle(16'h000c, st(16'h0008,ADD),  st(16'h0004,LH),   st(16'h0000,ADDI), BUB,               6'b100000);
        cycle(16'h000c, st(16'h0008,ADD),  BUB,               st(16'h0004,LH),   st(16'h0000,ADDI), 6'b001000);
        cycle(16'h000c, st(16'h0008,ADD),  BUB,               st(16'h0004,LH),   BUB,               6'b000000);
        cycle(16'h0010, st(16'h000c,MUL),  st(16'h0008,ADD),  BUB,               st(16'h0004,LH),   6'b000000);
        cycle(16'h0014, st(16'h0010,BEQ),  st(16'h000c,MUL),  st(16'h0008,ADD),  BUB,               6'b010000);
        cycle(16'h0014, st(16'h0010,BEQ),  st(16'h000c,MUL),  BUB,               st(16'h0008,ADD),  6'b000000);
        cycle(16'h0018, st(16'h0014,SH),   st(16'h0010,BEQ),  st(16'h000c,MUL),  BUB,               6'b000100);
        cycle(16'h0040, BUB,               BUB,               st(16'h0010,BEQ),  st(16'h000c,MUL),  6'b000010);
        cycle(16'h0080, BUB,               BUB,               BUB,               BUB,               6'b111111);
        rst = 1;
        @(posedge clk); #1;

        fa = $fopen("pipe.log", "r");
        fb = $fopen(GOLDEN, "r");
        na = 1; nb = 1;
        while (na != 0 || nb != 0) begin
            got = 0; want = 0;
            na = $fgets(got, fa);
            nb = $fgets(want, fb);
            if (got !== want) begin
                $display("FAIL: T11-5 got  %0s      want %0s", got, want);
                $finish;
            end
        end
        $display("PASS");
        $finish;
    end
endmodule
`default_nettype wire
