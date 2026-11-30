`default_nettype none
`timescale 1ns/1ps
`include "rv16_defs.vh"
module tb_pipe_id_ex;
    localparam W = 161;

    reg clk = 0, rst = 1, en = 0, flush = 0;
    always #10 clk = ~clk;

    reg  [W-1:0] in = 0;
    wire [W-1:0] out;
    wire id_valid, ex_valid;
    wire [15:0] id_pc, ex_pc;
    wire [31:0] id_inst, ex_inst;
    wire id_pred_taken, ex_pred_taken;
    wire [29:0] id_ctrl, ex_ctrl;
    wire [15:0] id_imm, ex_imm;
    wire [15:0] id_rs1_data, ex_rs1_data;
    wire [15:0] id_rs2_data, ex_rs2_data;
    wire [3:0] id_rs1, ex_rs1;
    wire [3:0] id_rs2, ex_rs2;
    wire [3:0] id_rd, ex_rd;
    wire id_exc, ex_exc;
    wire [3:0] id_exc_cause, ex_exc_cause;
    wire [15:0] id_exc_tval, ex_exc_tval;
    assign {id_valid, id_pc, id_inst, id_pred_taken, id_ctrl, id_imm, id_rs1_data, id_rs2_data, id_rs1, id_rs2, id_rd, id_exc, id_exc_cause, id_exc_tval} = in;
    assign out = {ex_valid, ex_pc, ex_inst, ex_pred_taken, ex_ctrl, ex_imm, ex_rs1_data, ex_rs2_data, ex_rs1, ex_rs2, ex_rd, ex_exc, ex_exc_cause, ex_exc_tval};

    pipe_id_ex dut (
        .clk(clk), .rst(rst), .en(en), .flush(flush),
        .id_valid(id_valid), .ex_valid(ex_valid),
        .id_pc(id_pc), .ex_pc(ex_pc),
        .id_inst(id_inst), .ex_inst(ex_inst),
        .id_pred_taken(id_pred_taken), .ex_pred_taken(ex_pred_taken),
        .id_ctrl(id_ctrl), .ex_ctrl(ex_ctrl),
        .id_imm(id_imm), .ex_imm(ex_imm),
        .id_rs1_data(id_rs1_data), .ex_rs1_data(ex_rs1_data),
        .id_rs2_data(id_rs2_data), .ex_rs2_data(ex_rs2_data),
        .id_rs1(id_rs1), .ex_rs1(ex_rs1),
        .id_rs2(id_rs2), .ex_rs2(ex_rs2),
        .id_rd(id_rd), .ex_rd(ex_rd),
        .id_exc(id_exc), .ex_exc(ex_exc),
        .id_exc_cause(id_exc_cause), .ex_exc_cause(ex_exc_cause),
        .id_exc_tval(id_exc_tval), .ex_exc_tval(ex_exc_tval)
    );

    localparam [W-1:0] MASK  = {{1{1'b1}}, 16'd0, {32{1'b1}}, {1{1'b1}}, {30{1'b1}}, 16'd0, 16'd0, 16'd0, 4'd0, 4'd0, {4{1'b1}}, {1{1'b1}}, 4'd0, 16'd0};
    localparam [W-1:0] BUB   = {1'b0, 16'd0, `NOP_INST, 1'b0, 30'd0, 16'd0, 16'd0, 16'd0, 4'd0, 4'd0, 4'd0, 1'b0, 4'd0, 16'd0};
    localparam [W-1:0] VALID = {1'b1, {(W-1){1'b0}}};
    localparam [W-1:0] A     = {1'b1, 16'h0010, 32'h00500093, 1'b1, 30'h112f, 16'h1121, 16'h1121, 16'h1121, 4'h5, 4'h5, 4'h5, 1'b1, 4'h5, 16'h1121};
    localparam [W-1:0] B     = {1'b1, 16'h0014, 32'h00128333, 1'b1, 30'h2240, 16'h2232, 16'h2232, 16'h2232, 4'h6, 4'h6, 4'h6, 1'b1, 4'h6, 16'h2232};

    integer i;

    task tick;  begin @(posedge clk); #1; end endtask

    task check(input [8*40-1:0] what, input [W-1:0] exp);
        if (out !== exp) begin
            $display("FAIL: %0s", what);
            $finish;
        end
    endtask

    initial begin
        $dumpfile("tb_pipe_id_ex.vcd");
        $dumpvars(0, tb_pipe_id_ex);

        rst = 1;                    tick;  check("T11-1 rst",           (out & ~MASK) | BUB);
        rst = 0; en = 1; in = A;    tick;  check("T11-1 load A",        A);
        en = 0;          in = B;    tick;  check("T11-1 hold",          A);
        flush = 1;                  tick;  check("T11-1 flush",         (A & ~MASK) | BUB);
        flush = 0; en = 1;          tick;  check("T11-1 load B",        B);
        flush = 1;       in = A;    tick;  check("T11-1 flush beats en", (B & ~MASK) | BUB);
        flush = 0;                  tick;  check("T11-1 load A",        A);
        rst = 1;         in = B;    tick;  check("T11-1 rst beats en",  (A & ~MASK) | BUB);
        rst = 0;

        in = {W{1'b1}};             tick;
        flush = 1;                  tick;  check("T11-2 bubble",        ~MASK | BUB);
        flush = 0;

        en = 1;
        for (i = 0; i < W; i = i + 1) begin
            in = {{(W-1){1'b0}}, 1'b1} << i;
            tick;  check("T11-4 walking one", in);
        end

        $display("PASS");
        $finish;
    end
endmodule
`default_nettype wire
