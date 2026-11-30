`default_nettype none
`include "rv16_defs.vh"
module pipe_id_ex (
    input  wire               clk, rst, en, flush,
    input  wire               id_valid,
    input  wire [15:0]        id_pc,
    input  wire [31:0]        id_inst,
    input  wire               id_pred_taken,
    input  wire [`CTRL_W-1:0] id_ctrl,
    input  wire [15:0]        id_imm,
    input  wire [15:0]        id_rs1_data,
    input  wire [15:0]        id_rs2_data,
    input  wire [3:0]         id_rs1,
    input  wire [3:0]         id_rs2,
    input  wire [3:0]         id_rd,
    input  wire               id_exc,
    input  wire [3:0]         id_exc_cause,
    input  wire [15:0]        id_exc_tval,
    output reg                ex_valid,
    output reg  [15:0]        ex_pc,
    output reg  [31:0]        ex_inst,
    output reg                ex_pred_taken,
    output reg  [`CTRL_W-1:0] ex_ctrl,
    output reg  [15:0]        ex_imm,
    output reg  [15:0]        ex_rs1_data,
    output reg  [15:0]        ex_rs2_data,
    output reg  [3:0]         ex_rs1,
    output reg  [3:0]         ex_rs2,
    output reg  [3:0]         ex_rd,
    output reg                ex_exc,
    output reg  [3:0]         ex_exc_cause,
    output reg  [15:0]        ex_exc_tval
);
    always @(posedge clk) begin
        if (rst | flush) begin
            ex_valid      <= 1'b0;
            ex_inst       <= `NOP_INST;
            ex_pred_taken <= 1'b0;
            ex_ctrl       <= {`CTRL_W{1'b0}};
            ex_rd         <= 4'd0;
            ex_exc        <= 1'b0;
        end else if (en) begin
            ex_valid      <= id_valid;
            ex_pc         <= id_pc;
            ex_inst       <= id_inst;
            ex_pred_taken <= id_pred_taken;
            ex_ctrl       <= id_ctrl;
            ex_imm        <= id_imm;
            ex_rs1_data   <= id_rs1_data;
            ex_rs2_data   <= id_rs2_data;
            ex_rs1        <= id_rs1;
            ex_rs2        <= id_rs2;
            ex_rd         <= id_rd;
            ex_exc        <= id_exc;
            ex_exc_cause  <= id_exc_cause;
            ex_exc_tval   <= id_exc_tval;
        end
    end
endmodule
`default_nettype wire
