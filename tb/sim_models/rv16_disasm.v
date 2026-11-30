`default_nettype none
`include "rv16_defs.vh"
// temporary stand-in for G03's rv16_disasm (T03 ports), only used to test pipe_monitor
// do not integrate - G24 must use G03's rtl/rv16_disasm.v
module rv16_disasm (
    input  wire [31:0]  inst,
    input  wire [15:0]  pc,
    output reg  [255:0] text
);
// synthesis translate_off
    wire [6:0] op  = inst[6:0];
    wire [2:0] f3  = inst[14:12];
    wire [6:0] f7  = inst[31:25];
    wire [4:0] rd  = inst[11:7];
    wire [4:0] rs1 = inst[19:15];
    wire [4:0] rs2 = inst[24:20];
    wire signed [15:0] imm_i = {{4{inst[31]}}, inst[31:20]};
    wire signed [15:0] imm_s = {{4{inst[31]}}, inst[31:25], inst[11:7]};
    wire [15:0] imm_b = {{4{inst[31]}}, inst[7], inst[30:25], inst[11:8], 1'b0};
    wire [15:0] imm_j = {inst[15:12], inst[20], inst[30:21], 1'b0};

    function [8*10-1:0] csr_name;
        input [11:0] a;
        begin
            case (a)
                `CSR_MSTATUS:   csr_name = "mstatus";
                `CSR_MISA:      csr_name = "misa";
                `CSR_MIE:       csr_name = "mie";
                `CSR_MTVEC:     csr_name = "mtvec";
                `CSR_MSCRATCH:  csr_name = "mscratch";
                `CSR_MEPC:      csr_name = "mepc";
                `CSR_MCAUSE:    csr_name = "mcause";
                `CSR_MTVAL:     csr_name = "mtval";
                `CSR_MIP:       csr_name = "mip";
                `CSR_MCYCLE:    csr_name = "mcycle";
                `CSR_MINSTRET:  csr_name = "minstret";
                `CSR_MCYCLEH:   csr_name = "mcycleh";
                `CSR_MINSTRETH: csr_name = "minstreth";
                `CSR_MHARTID:   csr_name = "mhartid";
                default:        csr_name = 0;
            endcase
        end
    endfunction

    function [255:0] left_pad;
        input [255:0] r;
        integer k;
        begin
            left_pad = r;
            for (k = 0; k < 32; k = k + 1)
                if (left_pad[255:248] == 8'h00) left_pad = left_pad << 8;
            for (k = 0; k < 32; k = k + 1)
                if (left_pad[8*k +: 8] == 8'h00) left_pad[8*k +: 8] = 8'h20;
        end
    endfunction

    reg [255:0]   r;
    reg [8*8-1:0] mn;
    reg [8*10-1:0] cn;
    reg           ok;
    always @* begin
        r  = 0;
        mn = 0;
        ok = 1'b1;
        cn = csr_name(inst[31:20]);
        case (op)
            `OP_LUI:   $sformat(r, "lui x%0d,0x%h", rd, inst[31:12]);
            `OP_AUIPC: $sformat(r, "auipc x%0d,0x%h", rd, inst[31:12]);
            `OP_JAL:   $sformat(r, "jal x%0d,0x%h", rd, pc + imm_j);
            `OP_JALR:  if (f3 == 3'b000) $sformat(r, "jalr x%0d,%0d(x%0d)", rd, imm_i, rs1);
                       else ok = 1'b0;
            `OP_BRANCH: begin
                case (f3)
                    `BR_EQ:  mn = "beq";   `BR_NE:  mn = "bne";
                    `BR_LT:  mn = "blt";   `BR_GE:  mn = "bge";
                    `BR_LTU: mn = "bltu";  `BR_GEU: mn = "bgeu";
                    default: ok = 1'b0;
                endcase
                if (ok) $sformat(r, "%0s x%0d,x%0d,0x%h", mn, rs1, rs2, pc + imm_b);
            end
            `OP_LOAD: begin
                case (f3)
                    3'b000: mn = "lb"; 3'b001: mn = "lh"; 3'b100: mn = "lbu";
                    default: ok = 1'b0;
                endcase
                if (ok) $sformat(r, "%0s x%0d,%0d(x%0d)", mn, rd, imm_i, rs1);
            end
            `OP_STORE: begin
                case (f3)
                    3'b000: mn = "sb"; 3'b001: mn = "sh";
                    default: ok = 1'b0;
                endcase
                if (ok) $sformat(r, "%0s x%0d,%0d(x%0d)", mn, rs2, imm_s, rs1);
            end
            `OP_IMM: begin
                case (f3)
                    3'b000: mn = "addi";  3'b010: mn = "slti"; 3'b011: mn = "sltiu";
                    3'b100: mn = "xori";  3'b110: mn = "ori";  3'b111: mn = "andi";
                    3'b001: begin mn = "slli"; ok = (inst[31:24] == 8'h00); end
                    3'b101: begin
                        if (inst[31:24] == 8'h00)      mn = "srli";
                        else if (inst[31:24] == 8'h40) mn = "srai";
                        else ok = 1'b0;
                    end
                    default: ok = 1'b0;
                endcase
                if (ok) begin
                    if (f3 == 3'b001 || f3 == 3'b101)
                        $sformat(r, "%0s x%0d,x%0d,%0d", mn, rd, rs1, inst[23:20]);
                    else
                        $sformat(r, "%0s x%0d,x%0d,%0d", mn, rd, rs1, imm_i);
                end
            end
            `OP_OP: begin
                if (f7 == 7'b0000000) begin
                    case (f3)
                        3'b000: mn = "add"; 3'b001: mn = "sll";  3'b010: mn = "slt";
                        3'b011: mn = "sltu"; 3'b100: mn = "xor"; 3'b101: mn = "srl";
                        3'b110: mn = "or";  default: mn = "and";
                    endcase
                end else if (f7 == 7'b0100000 && (f3 == 3'b000 || f3 == 3'b101)) begin
                    mn = (f3 == 3'b000) ? "sub" : "sra";
                end else if (f7 == 7'b0000001) begin
                    case (f3)
                        `MD_MUL:  mn = "mul";  `MD_MULH:   mn = "mulh";
                        `MD_MULHSU: mn = "mulhsu"; `MD_MULHU: mn = "mulhu";
                        `MD_DIV:  mn = "div";  `MD_DIVU:   mn = "divu";
                        `MD_REM:  mn = "rem";  default:    mn = "remu";
                    endcase
                end else ok = 1'b0;
                if (ok) $sformat(r, "%0s x%0d,x%0d,x%0d", mn, rd, rs1, rs2);
            end
            `OP_FENCE: if (f3 == 3'b000) r = "fence"; else ok = 1'b0;
            `OP_SYSTEM: begin
                if      (inst == `INST_ECALL)  r = "ecall";
                else if (inst == `INST_EBREAK) r = "ebreak";
                else if (inst == `INST_MRET)   r = "mret";
                else if (inst == `INST_WFI)    r = "wfi";
                else begin
                    case (f3)
                        3'b001: mn = "csrrw";  3'b010: mn = "csrrs";  3'b011: mn = "csrrc";
                        3'b101: mn = "csrrwi"; 3'b110: mn = "csrrsi"; 3'b111: mn = "csrrci";
                        default: ok = 1'b0;
                    endcase
                    if (ok) begin
                        if (cn != 0) begin
                            if (f3[2]) $sformat(r, "%0s x%0d,%0s,%0d",   mn, rd, cn, rs1);
                            else       $sformat(r, "%0s x%0d,%0s,x%0d",  mn, rd, cn, rs1);
                        end else begin
                            if (f3[2]) $sformat(r, "%0s x%0d,0x%h,%0d",  mn, rd, inst[31:20], rs1);
                            else       $sformat(r, "%0s x%0d,0x%h,x%0d", mn, rd, inst[31:20], rs1);
                        end
                    end
                end
            end
            default: ok = 1'b0;
        endcase
        if (!ok) $sformat(r, ".word 0x%h", inst);
        text = left_pad(r);
    end
// synthesis translate_on
endmodule
`default_nettype wire
