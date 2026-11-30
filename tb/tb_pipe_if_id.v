`default_nettype none
`timescale 1ns/1ps
`include "rv16_defs.vh"
module tb_pipe_if_id;
    localparam W = 71;

    reg clk = 0, rst = 1, en = 0, flush = 0;
    always #10 clk = ~clk;

    reg  [W-1:0] in = 0;
    wire [W-1:0] out;
    wire if_valid, id_valid;
    wire [15:0] if_pc, id_pc;
    wire [31:0] if_inst, id_inst;
    wire if_pred_taken, id_pred_taken;
    wire if_exc, id_exc;
    wire [3:0] if_exc_cause, id_exc_cause;
    wire [15:0] if_exc_tval, id_exc_tval;
    assign {if_valid, if_pc, if_inst, if_pred_taken, if_exc, if_exc_cause, if_exc_tval} = in;
    assign out = {id_valid, id_pc, id_inst, id_pred_taken, id_exc, id_exc_cause, id_exc_tval};

    pipe_if_id dut (
        .clk(clk), .rst(rst), .en(en), .flush(flush),
        .if_valid(if_valid), .id_valid(id_valid),
        .if_pc(if_pc), .id_pc(id_pc),
        .if_inst(if_inst), .id_inst(id_inst),
        .if_pred_taken(if_pred_taken), .id_pred_taken(id_pred_taken),
        .if_exc(if_exc), .id_exc(id_exc),
        .if_exc_cause(if_exc_cause), .id_exc_cause(id_exc_cause),
        .if_exc_tval(if_exc_tval), .id_exc_tval(id_exc_tval)
    );

    localparam [W-1:0] MASK  = {{1{1'b1}}, 16'd0, {32{1'b1}}, {1{1'b1}}, {1{1'b1}}, 4'd0, 16'd0};
    localparam [W-1:0] BUB   = {1'b0, 16'd0, `NOP_INST, 1'b0, 1'b0, 4'd0, 16'd0};
    localparam [W-1:0] VALID = {1'b1, {(W-1){1'b0}}};
    localparam [W-1:0] A     = {1'b1, 16'h0010, 32'h00500093, 1'b1, 1'b1, 4'h5, 16'h1121};
    localparam [W-1:0] B     = {1'b1, 16'h0014, 32'h00128333, 1'b1, 1'b1, 4'h6, 16'h2232};

    integer i;

    task tick;  begin @(posedge clk); #1; end endtask

    task check(input [8*40-1:0] what, input [W-1:0] exp);
        if (out !== exp) begin
            $display("FAIL: %0s", what);
            $finish;
        end
    endtask

    initial begin
        $dumpfile("tb_pipe_if_id.vcd");
        $dumpvars(0, tb_pipe_if_id);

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
