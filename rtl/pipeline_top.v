`default_nettype none
`include "rv16_defs.vh"

module pipeline_top (
    input wire                clk,
    input wire                rst,

    input wire                ifid_en, ifid_flush,
    input wire                idex_en, idex_flush,
    input wire                exmem_en, exmem_flush,
    input wire                memwb_en, memwb_flush,

    input wire                load_use, md_stall, mem_stall,
    input wire                ex_redirect, trap_take, mret_take,

    input wire                if_valid,
    input wire [15:0]         if_pc,
    input wire [31:0]         if_inst,
    input wire                if_pred_taken,
    input wire                if_exc,
    input wire [3:0]          if_exc_cause,
    input wire [15:0]         if_exc_tval,

    output wire               id_valid,
    output wire [15:0]        id_pc,
    output wire [31:0]        id_inst,
    output wire               id_pred_taken,
    output wire               id_exc,
    output wire [3:0]         id_exc_cause,
    output wire [15:0]        id_exc_tval,

    input wire [`CTRL_W-1:0]  id_ctrl,
    input wire [15:0]         id_imm,
    input wire [15:0]         id_rs1_data, id_rs2_data,
    input wire [3:0]          id_rs1, id_rs2, id_rd,

    output wire               ex_valid,
    output wire [15:0]        ex_pc,
    output wire [31:0]        ex_inst,
    output wire               ex_pred_taken,
    output wire [`CTRL_W-1:0] ex_ctrl,
    output wire [15:0]        ex_imm,
    output wire [15:0]        ex_rs1_data, ex_rs2_data,
    output wire [3:0]         ex_rs1, ex_rs2, ex_rd,
    output wire               ex_exc,
    output wire [3:0]         ex_exc_cause,
    output wire [15:0]        ex_exc_tval,

    input wire [15:0]         ex_result, ex_store_data,
    input wire                ex_merged_exc,
    input wire [3:0]          ex_merged_exc_cause,
    input wire [15:0]         ex_merged_exc_tval,

    output wire               mem_valid,
    output wire [15:0]        mem_pc,
    output wire [31:0]        mem_inst,
    output wire [`CTRL_W-1:0] mem_ctrl,
    output wire [15:0]        mem_result, mem_store_data,
    output wire [3:0]         mem_rd,
    output wire               mem_exc,
    output wire [3:0]         mem_exc_cause,
    output wire [15:0]        mem_exc_tval,

    input wire [15:0]         mem_wdata,

    output wire               wb_valid,
    output wire [15:0]        wb_pc,
    output wire [31:0]        wb_inst,
    output wire [3:0]         wb_rd,
    output wire               wb_rf_wen,
    output wire [15:0]        wb_wdata
);

    pipe_if_id u_ifid (
        .clk(clk), .rst(rst), .en(ifid_en), .flush(ifid_flush),
        .if_valid(if_valid), .if_pc(if_pc), .if_inst(if_inst),
        .if_pred_taken(if_pred_taken),
        .if_exc(if_exc), .if_exc_cause(if_exc_cause), .if_exc_tval(if_exc_tval),
        .id_valid(id_valid), .id_pc(id_pc), .id_inst(id_inst),
        .id_pred_taken(id_pred_taken),
        .id_exc(id_exc), .id_exc_cause(id_exc_cause), .id_exc_tval(id_exc_tval)
    );

    pipe_id_ex u_idex (
        .clk(clk), .rst(rst), .en(idex_en), .flush(idex_flush),
        .id_valid(id_valid), .id_pc(id_pc), .id_inst(id_inst),
        .id_pred_taken(id_pred_taken), .id_ctrl(id_ctrl), .id_imm(id_imm),
        .id_rs1_data(id_rs1_data), .id_rs2_data(id_rs2_data),
        .id_rs1(id_rs1), .id_rs2(id_rs2), .id_rd(id_rd),
        .id_exc(id_exc), .id_exc_cause(id_exc_cause), .id_exc_tval(id_exc_tval),
        .ex_valid(ex_valid), .ex_pc(ex_pc), .ex_inst(ex_inst),
        .ex_pred_taken(ex_pred_taken), .ex_ctrl(ex_ctrl), .ex_imm(ex_imm),
        .ex_rs1_data(ex_rs1_data), .ex_rs2_data(ex_rs2_data),
        .ex_rs1(ex_rs1), .ex_rs2(ex_rs2), .ex_rd(ex_rd),
        .ex_exc(ex_exc), .ex_exc_cause(ex_exc_cause), .ex_exc_tval(ex_exc_tval)
    );

    pipe_ex_mem u_exmem (
        .clk(clk), .rst(rst), .en(exmem_en), .flush(exmem_flush),
        .ex_valid(ex_valid), .ex_pc(ex_pc), .ex_inst(ex_inst), .ex_ctrl(ex_ctrl),
        .ex_result(ex_result), .ex_store_data(ex_store_data), .ex_rd(ex_rd),
        .ex_exc(ex_merged_exc), .ex_exc_cause(ex_merged_exc_cause),
        .ex_exc_tval(ex_merged_exc_tval),
        .mem_valid(mem_valid), .mem_pc(mem_pc), .mem_inst(mem_inst),
        .mem_ctrl(mem_ctrl), .mem_result(mem_result),
        .mem_store_data(mem_store_data), .mem_rd(mem_rd),
        .mem_exc(mem_exc), .mem_exc_cause(mem_exc_cause), .mem_exc_tval(mem_exc_tval)
    );

    pipe_mem_wb u_memwb (
        .clk(clk), .rst(rst), .en(memwb_en), .flush(memwb_flush),
        .mem_valid(mem_valid), .mem_pc(mem_pc), .mem_inst(mem_inst),
        .mem_rd(mem_rd), .mem_rf_wen(mem_ctrl[`C_RF_WEN]), .mem_wdata(mem_wdata),
        .wb_valid(wb_valid), .wb_pc(wb_pc), .wb_inst(wb_inst),
        .wb_rd(wb_rd), .wb_rf_wen(wb_rf_wen), .wb_wdata(wb_wdata)
    );

`ifndef SYNTHESIS
    pipe_monitor u_monitor (
        .clk(clk), .rst(rst), .if_pc(if_pc),
        .id_valid(id_valid), .id_pc(id_pc), .id_inst(id_inst),
        .ex_valid(ex_valid), .ex_pc(ex_pc), .ex_inst(ex_inst),
        .mem_valid(mem_valid), .mem_pc(mem_pc), .mem_inst(mem_inst),
        .wb_valid(wb_valid), .wb_pc(wb_pc), .wb_inst(wb_inst),
        .load_use(load_use), .md_stall(md_stall), .mem_stall(mem_stall),
        .ex_redirect(ex_redirect), .trap_take(trap_take), .mret_take(mret_take)
    );
`endif

endmodule
`default_nettype wire
