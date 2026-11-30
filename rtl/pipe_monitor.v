`default_nettype none
`include "rv16_defs.vh"
module pipe_monitor #(
    parameter LOGFILE = "pipe.log",
    parameter VERBOSE = 0
) (
    input wire        clk, rst,
    input wire [15:0] if_pc,
    input wire        id_valid,
    input wire [15:0] id_pc,
    input wire [31:0] id_inst,
    input wire        ex_valid,
    input wire [15:0] ex_pc,
    input wire [31:0] ex_inst,
    input wire        mem_valid,
    input wire [15:0] mem_pc,
    input wire [31:0] mem_inst,
    input wire        wb_valid,
    input wire [15:0] wb_pc,
    input wire [31:0] wb_inst,
    input wire        load_use, md_stall, mem_stall,
    input wire        ex_redirect, trap_take, mret_take
);
`ifdef RV16_DISASM
    wire [255:0] t_id, t_ex, t_mem, t_wb;
    rv16_disasm d_id  (.inst(id_inst),  .pc(id_pc),  .text(t_id));
    rv16_disasm d_ex  (.inst(ex_inst),  .pc(ex_pc),  .text(t_ex));
    rv16_disasm d_mem (.inst(mem_inst), .pc(mem_pc), .text(t_mem));
    rv16_disasm d_wb  (.inst(wb_inst),  .pc(wb_pc),  .text(t_wb));
`endif

    function [8*48-1:0] stage;
        input         v;
        input [15:0]  pc;
        input [31:0]  inst;
        input [255:0] txt;
        reg   [255:0] t;
        reg   [8*48-1:0] s;
        begin
            t = txt;
            while (t[7:0] == " ") t = t >> 8;
            if (v !== 1'b1)  s = "---- bubble";
`ifdef RV16_DISASM
            else $sformat(s, "%h %0s", pc, t);
`else
            else $sformat(s, "%h %h", pc, inst);
`endif
            stage = s;
        end
    endfunction

    reg [8*24-1:0]  ev;
    reg [8*240-1:0] line;
    integer cyc;
    always @* begin
        ev = 0;
        if (load_use    === 1'b1) $sformat(ev, "%0s LU", ev);
        if (md_stall    === 1'b1) $sformat(ev, "%0s MD", ev);
        if (mem_stall   === 1'b1) $sformat(ev, "%0s MS", ev);
        if (ex_redirect === 1'b1) $sformat(ev, "%0s BR", ev);
        if (trap_take   === 1'b1) $sformat(ev, "%0s TR", ev);
        if (mret_take   === 1'b1) $sformat(ev, "%0s MR", ev);
        if (ev == 0) ev = " -";
        $sformat(line, "c%06d IF %h | ID %0s | EX %0s | MEM %0s | WB %0s |%0s", cyc, if_pc,
`ifdef RV16_DISASM
                 stage(id_valid, id_pc, id_inst, t_id),     stage(ex_valid, ex_pc, ex_inst, t_ex),
                 stage(mem_valid, mem_pc, mem_inst, t_mem), stage(wb_valid, wb_pc, wb_inst, t_wb),
`else
                 stage(id_valid, id_pc, id_inst, 0),        stage(ex_valid, ex_pc, ex_inst, 0),
                 stage(mem_valid, mem_pc, mem_inst, 0),     stage(wb_valid, wb_pc, wb_inst, 0),
`endif
                 ev);
    end

    integer fd;
    initial begin
        fd  = $fopen(LOGFILE, "w");
        cyc = 1;
    end
    always @(posedge clk) begin
        if (rst) cyc <= 1;
        else begin
            $fwrite(fd, "%0s\n", line);
            $fflush(fd);
            if (VERBOSE == 1) $display("%0s", line);
            cyc <= cyc + 1;
        end
    end
endmodule
`default_nettype wire
