module mips(input clk, reset,
            output [31:0] pc,
            input [31:0] instr,
            output memwrite,
            output [31:0] aluout, writedata,
            input [31:0] readdata,
            output [1:0] dfs_mode,
            output clk_enable,
            output [31:0] total_cycles,
            output [31:0] active_ticks,
            output [31:0] idle_ticks);

    wire memtoreg, memwrite_c, branch;
    wire alusrc, regdst, regwrite, jump;
    wire [2:0] alucontrol;

    wire stall, flush_ex;
    wire [1:0] forward_a, forward_b;

    wire [4:0] rs_id, rt_id;
    wire [4:0] rs_ex, rt_ex;
    wire [4:0] writereg_ex, writereg_mem, writereg_wb;
    wire regwrite_ex, regwrite_mem, regwrite_wb;
    wire memtoreg_ex;
    wire zero_ex;
    wire pcsrc;

    wire gated_clk;
    wire [1:0] load_level;

    // DFS looks at these to estimate how busy the pipeline is
    wire bubble;
    wire nop_instr;
    assign bubble = flush_ex;
    assign nop_instr = (instr == 32'b0);

    assign pcsrc = branch & zero_ex;

    // decode controls for the current instruction
    controller c(instr[31:26], instr[5:0],
                 memtoreg, memwrite_c, branch,
                 alusrc, regdst, regwrite, jump,
                 alucontrol);

    // main five-stage pipeline
    datapath dp(gated_clk, reset,
                memtoreg, memwrite_c, branch,
                alusrc, regdst, regwrite, jump,
                alucontrol,
                stall, flush_ex,
                forward_a, forward_b,
                pcsrc,
                pc, instr,
                memwrite,
                aluout, writedata, readdata,
                rs_id, rt_id,
                rs_ex, rt_ex,
                writereg_ex, writereg_mem, writereg_wb,
                regwrite_ex, regwrite_mem, regwrite_wb,
                memtoreg_ex,
                zero_ex);

    // stall/flush logic and ALU operand forwarding
    hazard_unit hu(rs_id, rt_id,
                   rs_ex, rt_ex,
                   writereg_ex, writereg_mem,
                   regwrite_ex, regwrite_mem,
                   memtoreg_ex,
                   pcsrc, jump,
                   stall, flush_ex);

    forward_unit fu(rs_ex, rt_ex,
                    writereg_mem, writereg_wb,
                    regwrite_mem, regwrite_wb,
                    forward_a, forward_b);

    workload_detector wd(clk, reset,
                         stall, bubble, nop_instr,
                         load_level);

    dfs_controller dc(clk, reset,
                      load_level,
                      clk_enable, dfs_mode);

    clk_gate cg(clk, clk_enable, gated_clk);

    perf_monitor pm(clk, reset,
                    clk_enable,
                    total_cycles, active_ticks, idle_ticks);

endmodule
