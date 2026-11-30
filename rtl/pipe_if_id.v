`default_nettype none
`include "rv16_defs.vh"
module pipe_if_id (
    input  wire        clk, rst, en, flush,
    input  wire        if_valid,
    input  wire [15:0] if_pc,
    input  wire [31:0] if_inst,
    input  wire        if_pred_taken,
    input  wire        if_exc,
    input  wire [3:0]  if_exc_cause,
    input  wire [15:0] if_exc_tval,
    output reg         id_valid,
    output reg  [15:0] id_pc,
    output reg  [31:0] id_inst,
    output reg         id_pred_taken,
    output reg         id_exc,
    output reg  [3:0]  id_exc_cause,
    output reg  [15:0] id_exc_tval
);
    always @(posedge clk) begin
        if (rst | flush) begin
            id_valid      <= 1'b0;
            id_inst       <= `NOP_INST;
            id_pred_taken <= 1'b0;
            id_exc        <= 1'b0;
        end else if (en) begin
            id_valid      <= if_valid;
            id_pc         <= if_pc;
            id_inst       <= if_inst;
            id_pred_taken <= if_pred_taken;
            id_exc        <= if_exc;
            id_exc_cause  <= if_exc_cause;
            id_exc_tval   <= if_exc_tval;
        end
    end
endmodule
`default_nettype wire
