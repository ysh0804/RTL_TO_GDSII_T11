`default_nettype none
`include "rv16_defs.vh"
module pipe_mem_wb (
    input  wire        clk, rst, en, flush,
    input  wire        mem_valid,
    input  wire [15:0] mem_pc,
    input  wire [31:0] mem_inst,
    input  wire [3:0]  mem_rd,
    input  wire        mem_rf_wen,
    input  wire [15:0] mem_wdata,
    output reg         wb_valid,
    output reg  [15:0] wb_pc,
    output reg  [31:0] wb_inst,
    output reg  [3:0]  wb_rd,
    output reg         wb_rf_wen,
    output reg  [15:0] wb_wdata
);
    always @(posedge clk) begin
        if (rst | flush) begin
            wb_valid  <= 1'b0;
            wb_inst   <= `NOP_INST;
            wb_rd     <= 4'd0;
            wb_rf_wen <= 1'b0;
        end else if (en) begin
            wb_valid  <= mem_valid;
            wb_pc     <= mem_pc;
            wb_inst   <= mem_inst;
            wb_rd     <= mem_rd;
            wb_rf_wen <= mem_rf_wen;
            wb_wdata  <= mem_wdata;
        end else begin
            wb_valid  <= 1'b0;
        end
    end
endmodule
`default_nettype wire
