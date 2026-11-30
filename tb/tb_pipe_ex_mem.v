`default_nettype none
`timescale 1ns/1ps
`include "rv16_defs.vh"
module tb_pipe_ex_mem;
    localparam W = 136;

    reg clk = 0, rst = 1, en = 0, flush = 0;
    always #10 clk = ~clk;

    reg  [W-1:0] in = 0;
    wire [W-1:0] out;
    wire ex_valid, mem_valid;
    wire [15:0] ex_pc, mem_pc;
    wire [31:0] ex_inst, mem_inst;
    wire [29:0] ex_ctrl, mem_ctrl;
    wire [15:0] ex_result, mem_result;
    wire [15:0] ex_store_data, mem_store_data;
    wire [3:0] ex_rd, mem_rd;
    wire ex_exc, mem_exc;
    wire [3:0] ex_exc_cause, mem_exc_cause;
    wire [15:0] ex_exc_tval, mem_exc_tval;
    assign {ex_valid, ex_pc, ex_inst, ex_ctrl, ex_result, ex_store_data, ex_rd, ex_exc, ex_exc_cause, ex_exc_tval} = in;
    assign out = {mem_valid, mem_pc, mem_inst, mem_ctrl, mem_result, mem_store_data, mem_rd, mem_exc, mem_exc_cause, mem_exc_tval};

    pipe_ex_mem dut (
        .clk(clk), .rst(rst), .en(en), .flush(flush),
        .ex_valid(ex_valid), .mem_valid(mem_valid),
        .ex_pc(ex_pc), .mem_pc(mem_pc),
        .ex_inst(ex_inst), .mem_inst(mem_inst),
        .ex_ctrl(ex_ctrl), .mem_ctrl(mem_ctrl),
        .ex_result(ex_result), .mem_result(mem_result),
        .ex_store_data(ex_store_data), .mem_store_data(mem_store_data),
        .ex_rd(ex_rd), .mem_rd(mem_rd),
        .ex_exc(ex_exc), .mem_exc(mem_exc),
        .ex_exc_cause(ex_exc_cause), .mem_exc_cause(mem_exc_cause),
        .ex_exc_tval(ex_exc_tval), .mem_exc_tval(mem_exc_tval)
    );

    localparam [W-1:0] MASK  = {{1{1'b1}}, 16'd0, {32{1'b1}}, {30{1'b1}}, 16'd0, 16'd0, {4{1'b1}}, {1{1'b1}}, 4'd0, 16'd0};
    localparam [W-1:0] BUB   = {1'b0, 16'd0, `NOP_INST, 30'd0, 16'd0, 16'd0, 4'd0, 1'b0, 4'd0, 16'd0};
    localparam [W-1:0] VALID = {1'b1, {(W-1){1'b0}}};
    localparam [W-1:0] A     = {1'b1, 16'h0010, 32'h00500093, 30'h112f, 16'h1121, 16'h1121, 4'h5, 1'b1, 4'h5, 16'h1121};
    localparam [W-1:0] B     = {1'b1, 16'h0014, 32'h00128333, 30'h2240, 16'h2232, 16'h2232, 4'h6, 1'b1, 4'h6, 16'h2232};

    integer i;

    task tick;  begin @(posedge clk); #1; end endtask

    task check(input [8*40-1:0] what, input [W-1:0] exp);
        if (out !== exp) begin
            $display("FAIL: %0s", what);
            $finish;
        end
    endtask

    initial begin
        $dumpfile("tb_pipe_ex_mem.vcd");
        $dumpvars(0, tb_pipe_ex_mem);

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
