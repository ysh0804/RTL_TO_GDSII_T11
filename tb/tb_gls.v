`default_nettype none
`timescale 1ns/1ps
`include "rv16_defs.vh"
// gate level check: pipeline_top_gl is the synthesised (or routed) netlist of pipeline_top with the
// module renamed, made by "make gls" or asic/run_flow.sh
// it is checked against the rtl, 5000 cycles of random inputs, all outputs every cycle
`ifndef GLS_VCD
`define GLS_VCD "gls.vcd"
`endif
module tb_gls;
    reg clk = 0;
    always #10 clk = ~clk;

    reg rst;
    reg ifid_en, ifid_flush, idex_en, idex_flush;
    reg exmem_en, exmem_flush, memwb_en, memwb_flush;
    reg load_use, md_stall, mem_stall, ex_redirect, trap_take, mret_take;

    reg if_valid, if_pred_taken, if_exc;
    reg [15:0] if_pc, if_exc_tval;
    reg [31:0] if_inst;
    reg [3:0] if_exc_cause;
    reg [29:0] id_ctrl;
    reg [15:0] id_imm, id_rs1_data, id_rs2_data;
    reg [3:0] id_rs1, id_rs2, id_rd;
    reg [15:0] ex_result, ex_store_data, ex_merged_exc_tval;
    reg ex_merged_exc;
    reg [3:0] ex_merged_exc_cause;
    reg [15:0] mem_wdata;

    wire r_id_valid, g_id_valid;
    wire [15:0] r_id_pc, g_id_pc;
    wire [31:0] r_id_inst, g_id_inst;
    wire r_id_pred_taken, g_id_pred_taken;
    wire r_id_exc, g_id_exc;
    wire [3:0] r_id_exc_cause, g_id_exc_cause;
    wire [15:0] r_id_exc_tval, g_id_exc_tval;

    wire r_ex_valid, g_ex_valid;
    wire [15:0] r_ex_pc, g_ex_pc;
    wire [31:0] r_ex_inst, g_ex_inst;
    wire r_ex_pred_taken, g_ex_pred_taken;
    wire [29:0] r_ex_ctrl, g_ex_ctrl;
    wire [15:0] r_ex_imm, g_ex_imm;
    wire [15:0] r_ex_rs1_data, g_ex_rs1_data;
    wire [15:0] r_ex_rs2_data, g_ex_rs2_data;
    wire [3:0] r_ex_rs1, g_ex_rs1;
    wire [3:0] r_ex_rs2, g_ex_rs2;
    wire [3:0] r_ex_rd, g_ex_rd;
    wire r_ex_exc, g_ex_exc;
    wire [3:0] r_ex_exc_cause, g_ex_exc_cause;
    wire [15:0] r_ex_exc_tval, g_ex_exc_tval;

    wire r_mem_valid, g_mem_valid;
    wire [15:0] r_mem_pc, g_mem_pc;
    wire [31:0] r_mem_inst, g_mem_inst;
    wire [29:0] r_mem_ctrl, g_mem_ctrl;
    wire [15:0] r_mem_result, g_mem_result;
    wire [15:0] r_mem_store_data, g_mem_store_data;
    wire [3:0] r_mem_rd, g_mem_rd;
    wire r_mem_exc, g_mem_exc;
    wire [3:0] r_mem_exc_cause, g_mem_exc_cause;
    wire [15:0] r_mem_exc_tval, g_mem_exc_tval;

    wire r_wb_valid, g_wb_valid;
    wire [15:0] r_wb_pc, g_wb_pc;
    wire [31:0] r_wb_inst, g_wb_inst;
    wire [3:0] r_wb_rd, g_wb_rd;
    wire r_wb_rf_wen, g_wb_rf_wen;
    wire [15:0] r_wb_wdata, g_wb_wdata;

    pipeline_top rtl (
        .clk(clk), .rst(rst),
        .ifid_en(ifid_en), .ifid_flush(ifid_flush), .idex_en(idex_en), .idex_flush(idex_flush),
        .exmem_en(exmem_en), .exmem_flush(exmem_flush), .memwb_en(memwb_en), .memwb_flush(memwb_flush),
        .load_use(load_use), .md_stall(md_stall), .mem_stall(mem_stall),
        .ex_redirect(ex_redirect), .trap_take(trap_take), .mret_take(mret_take),
        .if_valid(if_valid), .if_pc(if_pc), .if_inst(if_inst), .if_pred_taken(if_pred_taken),
        .if_exc(if_exc), .if_exc_cause(if_exc_cause), .if_exc_tval(if_exc_tval),
        .id_valid(r_id_valid), .id_pc(r_id_pc), .id_inst(r_id_inst), .id_pred_taken(r_id_pred_taken),
        .id_exc(r_id_exc), .id_exc_cause(r_id_exc_cause), .id_exc_tval(r_id_exc_tval),
        .id_ctrl(id_ctrl), .id_imm(id_imm), .id_rs1_data(id_rs1_data), .id_rs2_data(id_rs2_data),
        .id_rs1(id_rs1), .id_rs2(id_rs2), .id_rd(id_rd),
        .ex_valid(r_ex_valid), .ex_pc(r_ex_pc), .ex_inst(r_ex_inst), .ex_pred_taken(r_ex_pred_taken),
        .ex_ctrl(r_ex_ctrl), .ex_imm(r_ex_imm), .ex_rs1_data(r_ex_rs1_data), .ex_rs2_data(r_ex_rs2_data),
        .ex_rs1(r_ex_rs1), .ex_rs2(r_ex_rs2), .ex_rd(r_ex_rd),
        .ex_exc(r_ex_exc), .ex_exc_cause(r_ex_exc_cause), .ex_exc_tval(r_ex_exc_tval),
        .ex_result(ex_result), .ex_store_data(ex_store_data),
        .ex_merged_exc(ex_merged_exc), .ex_merged_exc_cause(ex_merged_exc_cause), .ex_merged_exc_tval(ex_merged_exc_tval),
        .mem_valid(r_mem_valid), .mem_pc(r_mem_pc), .mem_inst(r_mem_inst), .mem_ctrl(r_mem_ctrl),
        .mem_result(r_mem_result), .mem_store_data(r_mem_store_data), .mem_rd(r_mem_rd),
        .mem_exc(r_mem_exc), .mem_exc_cause(r_mem_exc_cause), .mem_exc_tval(r_mem_exc_tval),
        .mem_wdata(mem_wdata),
        .wb_valid(r_wb_valid), .wb_pc(r_wb_pc), .wb_inst(r_wb_inst),
        .wb_rd(r_wb_rd), .wb_rf_wen(r_wb_rf_wen), .wb_wdata(r_wb_wdata)
    );

    pipeline_top_gl gl (
        .clk(clk), .rst(rst),
        .ifid_en(ifid_en), .ifid_flush(ifid_flush), .idex_en(idex_en), .idex_flush(idex_flush),
        .exmem_en(exmem_en), .exmem_flush(exmem_flush), .memwb_en(memwb_en), .memwb_flush(memwb_flush),
        .load_use(load_use), .md_stall(md_stall), .mem_stall(mem_stall),
        .ex_redirect(ex_redirect), .trap_take(trap_take), .mret_take(mret_take),
        .if_valid(if_valid), .if_pc(if_pc), .if_inst(if_inst), .if_pred_taken(if_pred_taken),
        .if_exc(if_exc), .if_exc_cause(if_exc_cause), .if_exc_tval(if_exc_tval),
        .id_valid(g_id_valid), .id_pc(g_id_pc), .id_inst(g_id_inst), .id_pred_taken(g_id_pred_taken),
        .id_exc(g_id_exc), .id_exc_cause(g_id_exc_cause), .id_exc_tval(g_id_exc_tval),
        .id_ctrl(id_ctrl), .id_imm(id_imm), .id_rs1_data(id_rs1_data), .id_rs2_data(id_rs2_data),
        .id_rs1(id_rs1), .id_rs2(id_rs2), .id_rd(id_rd),
        .ex_valid(g_ex_valid), .ex_pc(g_ex_pc), .ex_inst(g_ex_inst), .ex_pred_taken(g_ex_pred_taken),
        .ex_ctrl(g_ex_ctrl), .ex_imm(g_ex_imm), .ex_rs1_data(g_ex_rs1_data), .ex_rs2_data(g_ex_rs2_data),
        .ex_rs1(g_ex_rs1), .ex_rs2(g_ex_rs2), .ex_rd(g_ex_rd),
        .ex_exc(g_ex_exc), .ex_exc_cause(g_ex_exc_cause), .ex_exc_tval(g_ex_exc_tval),
        .ex_result(ex_result), .ex_store_data(ex_store_data),
        .ex_merged_exc(ex_merged_exc), .ex_merged_exc_cause(ex_merged_exc_cause), .ex_merged_exc_tval(ex_merged_exc_tval),
        .mem_valid(g_mem_valid), .mem_pc(g_mem_pc), .mem_inst(g_mem_inst), .mem_ctrl(g_mem_ctrl),
        .mem_result(g_mem_result), .mem_store_data(g_mem_store_data), .mem_rd(g_mem_rd),
        .mem_exc(g_mem_exc), .mem_exc_cause(g_mem_exc_cause), .mem_exc_tval(g_mem_exc_tval),
        .mem_wdata(mem_wdata),
        .wb_valid(g_wb_valid), .wb_pc(g_wb_pc), .wb_inst(g_wb_inst),
        .wb_rd(g_wb_rd), .wb_rf_wen(g_wb_rf_wen), .wb_wdata(g_wb_wdata)
    );

    wire [437:0] out_rtl = {
        r_id_valid, r_id_pc, r_id_inst, r_id_pred_taken, r_id_exc, r_id_exc_cause, r_id_exc_tval,
        r_ex_valid, r_ex_pc, r_ex_inst, r_ex_pred_taken, r_ex_ctrl, r_ex_imm, r_ex_rs1_data, r_ex_rs2_data,
        r_ex_rs1, r_ex_rs2, r_ex_rd, r_ex_exc, r_ex_exc_cause, r_ex_exc_tval,
        r_mem_valid, r_mem_pc, r_mem_inst, r_mem_ctrl, r_mem_result, r_mem_store_data, r_mem_rd,
        r_mem_exc, r_mem_exc_cause, r_mem_exc_tval,
        r_wb_valid, r_wb_pc, r_wb_inst, r_wb_rd, r_wb_rf_wen, r_wb_wdata};

    wire [437:0] out_gl = {
        g_id_valid, g_id_pc, g_id_inst, g_id_pred_taken, g_id_exc, g_id_exc_cause, g_id_exc_tval,
        g_ex_valid, g_ex_pc, g_ex_inst, g_ex_pred_taken, g_ex_ctrl, g_ex_imm, g_ex_rs1_data, g_ex_rs2_data,
        g_ex_rs1, g_ex_rs2, g_ex_rd, g_ex_exc, g_ex_exc_cause, g_ex_exc_tval,
        g_mem_valid, g_mem_pc, g_mem_inst, g_mem_ctrl, g_mem_result, g_mem_store_data, g_mem_rd,
        g_mem_exc, g_mem_exc_cause, g_mem_exc_tval,
        g_wb_valid, g_wb_pc, g_wb_inst, g_wb_rd, g_wb_rf_wen, g_wb_wdata};

    integer i, errors = 0, checks = 0, xs = 0;

    task random_inputs;
        begin
            {if_valid, if_pc, if_inst, if_pred_taken, if_exc, if_exc_cause, if_exc_tval} = {$random, $random, $random};
            {id_ctrl, id_imm, id_rs1_data, id_rs2_data, id_rs1, id_rs2, id_rd} = {$random, $random, $random};
            {ex_result, ex_store_data, ex_merged_exc, ex_merged_exc_cause, ex_merged_exc_tval} = {$random, $random};
            mem_wdata = $random;
            {load_use, md_stall, mem_stall, ex_redirect, trap_take, mret_take} = $random;
            ifid_en = ($random % 5) != 0;
            idex_en = ($random % 5) != 0;
            exmem_en = ($random % 5) != 0;
            memwb_en = ($random % 5) != 0;
            ifid_flush = ($random % 7) == 0;
            idex_flush = ($random % 7) == 0;
            exmem_flush = ($random % 7) == 0;
            memwb_flush = ($random % 7) == 0;
        end
    endtask

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile(`GLS_VCD);
            $dumpvars(0, gl);
        end

        rst = 1;
        random_inputs;
        {ifid_en, idex_en, exmem_en, memwb_en} = 4'b1111;
        {ifid_flush, idex_flush, exmem_flush, memwb_flush} = 4'b0000;
        repeat (3) @(negedge clk);
        rst = 0;
        // load every stage once so the held fields are not x
        repeat (5) @(negedge clk);

        for (i = 0; i < 5000; i = i + 1) begin
            random_inputs;
            rst = ($random % 97) == 0;
            @(negedge clk);
            checks = checks + 1;
            if ((^out_gl) === 1'bx)
                xs = xs + 1;
            if (out_rtl !== out_gl) begin
                errors = errors + 1;
                if (errors < 5)
                    $display("GLS mismatch at cycle %0d", i);
            end
        end

        $display("GLS: %0d cycles compared, %0d output-vector mismatches, %0d cycles with X on any output", checks, errors, xs);
        if (errors == 0 && xs == 0)
            $display("PASS");
        else
            $display("FAIL: %0d errors", errors + xs);
        $finish;
    end
endmodule
`default_nettype wire
