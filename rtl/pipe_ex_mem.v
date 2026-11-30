`default_nettype none
`include "rv16_defs.vh"
module pipe_ex_mem (
    input  wire               clk, rst, en, flush,
    input  wire               ex_valid,
    input  wire [15:0]        ex_pc,
    input  wire [31:0]        ex_inst,
    input  wire [`CTRL_W-1:0] ex_ctrl,
    input  wire [15:0]        ex_result,
    input  wire [15:0]        ex_store_data,
    input  wire [3:0]         ex_rd,
    input  wire               ex_exc,
    input  wire [3:0]         ex_exc_cause,
    input  wire [15:0]        ex_exc_tval,
    output reg                mem_valid,
    output reg  [15:0]        mem_pc,
    output reg  [31:0]        mem_inst,
    output reg  [`CTRL_W-1:0] mem_ctrl,
    output reg  [15:0]        mem_result,
    output reg  [15:0]        mem_store_data,
    output reg  [3:0]         mem_rd,
    output reg                mem_exc,
    output reg  [3:0]         mem_exc_cause,
    output reg  [15:0]        mem_exc_tval
);
    always @(posedge clk) begin
        if (rst | flush) begin
            mem_valid      <= 1'b0;
            mem_inst       <= `NOP_INST;
            mem_ctrl       <= {`CTRL_W{1'b0}};
            mem_rd         <= 4'd0;
            mem_exc        <= 1'b0;
        end else if (en) begin
            mem_valid      <= ex_valid;
            mem_pc         <= ex_pc;
            mem_inst       <= ex_inst;
            mem_ctrl       <= ex_ctrl;
            mem_result     <= ex_result;
            mem_store_data <= ex_store_data;
            mem_rd         <= ex_rd;
            mem_exc        <= ex_exc;
            mem_exc_cause  <= ex_exc_cause;
            mem_exc_tval   <= ex_exc_tval;
        end
    end
endmodule
`default_nettype wire
