`default_nettype none
`timescale 1ns/1ps
`include "rv16_defs.vh"
module tb_pipe_mem_wb;
    localparam W = 70;

    reg clk = 0, rst = 1, en = 0, flush = 0;
    always #10 clk = ~clk;

    reg  [W-1:0] in = 0;
    wire [W-1:0] out;
    wire mem_valid, wb_valid;
    wire [15:0] mem_pc, wb_pc;
    wire [31:0] mem_inst, wb_inst;
    wire [3:0] mem_rd, wb_rd;
    wire mem_rf_wen, wb_rf_wen;
    wire [15:0] mem_wdata, wb_wdata;
    assign {mem_valid, mem_pc, mem_inst, mem_rd, mem_rf_wen, mem_wdata} = in;
    assign out = {wb_valid, wb_pc, wb_inst, wb_rd, wb_rf_wen, wb_wdata};

    pipe_mem_wb dut (
        .clk(clk), .rst(rst), .en(en), .flush(flush),
        .mem_valid(mem_valid), .wb_valid(wb_valid),
        .mem_pc(mem_pc), .wb_pc(wb_pc),
        .mem_inst(mem_inst), .wb_inst(wb_inst),
        .mem_rd(mem_rd), .wb_rd(wb_rd),
        .mem_rf_wen(mem_rf_wen), .wb_rf_wen(wb_rf_wen),
        .mem_wdata(mem_wdata), .wb_wdata(wb_wdata)
    );

    localparam [W-1:0] MASK  = {{1{1'b1}}, 16'd0, {32{1'b1}}, {4{1'b1}}, {1{1'b1}}, 16'd0};
    localparam [W-1:0] BUB   = {1'b0, 16'd0, `NOP_INST, 4'd0, 1'b0, 16'd0};
    localparam [W-1:0] VALID = {1'b1, {(W-1){1'b0}}};
    localparam [W-1:0] A     = {1'b1, 16'h0010, 32'h00500093, 4'h5, 1'b1, 16'h1121};
    localparam [W-1:0] B     = {1'b1, 16'h0014, 32'h00128333, 4'h6, 1'b1, 16'h2232};

    integer i;

    task tick;  begin @(posedge clk); #1; end endtask

    task check(input [8*40-1:0] what, input [W-1:0] exp);
        if (out !== exp) begin
            $display("FAIL: %0s", what);
            $finish;
        end
    endtask

    initial begin
        $dumpfile("tb_pipe_mem_wb.vcd");
        $dumpvars(0, tb_pipe_mem_wb);

        rst = 1;                    tick;  check("T11-1 rst",           (out & ~MASK) | BUB);
        rst = 0; en = 1; in = A;    tick;  check("T11-1 load A",        A);
        en = 0;          in = B;    tick;  check("T11-1 hold",          A & ~VALID);
        flush = 1;                  tick;  check("T11-1 flush",         (A & ~MASK) | BUB);
        flush = 0; en = 1;          tick;  check("T11-1 load B",        B);
        flush = 1;       in = A;    tick;  check("T11-1 flush beats en", (B & ~MASK) | BUB);
        flush = 0;                  tick;  check("T11-1 load A",        A);
        rst = 1;         in = B;    tick;  check("T11-1 rst beats en",  (A & ~MASK) | BUB);
        rst = 0;

        in = {W{1'b1}};             tick;
        flush = 1;                  tick;  check("T11-2 bubble",        ~MASK | BUB);
        flush = 0;

        en = 1; in = A; tick;  check("T11-3 load A",          A);
        en = 0; in = B; tick;  check("T11-3 held cycle 1",    A & ~VALID);
                        tick;  check("T11-3 held cycle 2",    A & ~VALID);
        en = 1;         tick;  check("T11-3 release loads B", B);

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
