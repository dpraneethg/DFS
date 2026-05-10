module datapath(input clk, reset,
                input memtoreg, memwrite, branch,
                input alusrc, regdst, regwrite, jump,
                input [2:0] alucontrol,
                input stall, flush_ex,
                input [1:0] forward_a, forward_b,
                input pcsrc,
                output reg [31:0] pc,
                input [31:0] instr,
                output memwrite_out,
                output [31:0] aluout, writedata,
                input [31:0] readdata,
                output [4:0] rs_id, rt_id,
                output [4:0] rs_ex, rt_ex,
                output [4:0] writereg_ex, writereg_mem, writereg_wb,
                output regwrite_ex, regwrite_mem, regwrite_wb,
                output memtoreg_ex,
                output zero_ex);

    // pipeline registers
    reg [31:0] instr_if_id;
    reg [31:0] pcplus4_if_id;

    reg memtoreg_id_ex, memwrite_id_ex, alusrc_id_ex;
    reg regdst_id_ex, regwrite_id_ex;
    reg [2:0] alucontrol_id_ex;
    reg [31:0] srca_id_ex, srcb_id_ex;
    reg [31:0] signimm_id_ex;
    reg [31:0] pcplus4_id_ex;
    reg [4:0] rs_id_ex, rt_id_ex, rd_id_ex;

    reg memtoreg_ex_mem, memwrite_ex_mem, regwrite_ex_mem;
    reg [31:0] aluout_ex_mem;
    reg [31:0] writedata_ex_mem;
    reg [4:0] writereg_ex_mem;

    reg memtoreg_mem_wb, regwrite_mem_wb;
    reg [31:0] aluout_mem_wb, readdata_mem_wb;
    reg [4:0] writereg_mem_wb;

    wire [31:0] pcplus4_if, pcnext, pcnextbr;
    wire [31:0] srca_id, srcb_id, signimm_id;
    wire [4:0] writereg_id;
    wire [31:0] srca_fwd, srcb_fwd, srcb_alu;
    wire [31:0] aluout_ex;
    wire [31:0] signimmsh_ex, pcbranch_ex;
    wire [31:0] result_wb;
    wire [4:0] writereg_ex_wire;

    // values needed by the hazard and forwarding units
    assign memtoreg_ex = memtoreg_id_ex;
    assign regwrite_ex = regwrite_id_ex;
    assign rs_ex = rs_id_ex;
    assign rt_ex = rt_id_ex;
    assign writereg_ex = writereg_ex_mem;

    assign regwrite_mem = regwrite_ex_mem;
    assign writereg_mem = writereg_ex_mem;
    assign memwrite_out = memwrite_ex_mem;
    assign aluout = aluout_ex_mem;
    assign writedata = writedata_ex_mem;

    assign regwrite_wb = regwrite_mem_wb;
    assign writereg_wb = writereg_mem_wb;

    // PC only moves when the hazard unit does not stall it
    always @(posedge clk or posedge reset)
        if (reset) pc <= 32'b0;
        else if (~stall) pc <= pcnext;

    adder pcadd1(pc, 32'd4, pcplus4_if);

    sl2 immsh(signimm_id_ex, signimmsh_ex);
    adder pcadd2(pcplus4_id_ex, signimmsh_ex, pcbranch_ex);

    // branch is chosen first, then jump can override it
    mux2 #(32) pcbrmux(pcplus4_if, pcbranch_ex, pcsrc, pcnextbr);
    mux2 #(32) pcjmux(pcnextbr,
                      {pcplus4_if_id[31:28], instr_if_id[25:0], 2'b00},
                      jump, pcnext);

    // IF/ID holds during stalls and clears on reset or flush
    always @(posedge clk or posedge reset)
        if (reset | flush_ex) begin
            instr_if_id <= 32'b0;
            pcplus4_if_id <= 32'b0;
        end else if (~stall) begin
            instr_if_id <= instr;
            pcplus4_if_id <= pcplus4_if;
        end

    assign rs_id = instr_if_id[25:21];
    assign rt_id = instr_if_id[20:16];

    regfile rf(clk,
               regwrite_mem_wb,
               rs_id, rt_id,
               writereg_mem_wb, result_wb,
               srca_id, srcb_id);

    signext se(instr_if_id[15:0], signimm_id);

    // destination register before it enters the EX stage
    mux2 #(5) wrmux(instr_if_id[20:16], instr_if_id[15:11],
                    regdst, writereg_id);

    // writeback value goes straight back into the register file
    mux2 #(32) resmux(aluout_mem_wb, readdata_mem_wb,
                      memtoreg_mem_wb, result_wb);

    // zeroing this register inserts a bubble
    always @(posedge clk or posedge reset)
        if (reset | flush_ex) begin
            memtoreg_id_ex <= 0;
            memwrite_id_ex <= 0;
            alusrc_id_ex <= 0;
            regdst_id_ex <= 0;
            regwrite_id_ex <= 0;
            alucontrol_id_ex <= 3'b0;
            srca_id_ex <= 32'b0;
            srcb_id_ex <= 32'b0;
            signimm_id_ex <= 32'b0;
            pcplus4_id_ex <= 32'b0;
            rs_id_ex <= 5'b0;
            rt_id_ex <= 5'b0;
            rd_id_ex <= 5'b0;
        end else begin
            memtoreg_id_ex <= memtoreg;
            memwrite_id_ex <= memwrite;
            alusrc_id_ex <= alusrc;
            regdst_id_ex <= regdst;
            regwrite_id_ex <= regwrite;
            alucontrol_id_ex <= alucontrol;
            srca_id_ex <= srca_id;
            srcb_id_ex <= srcb_id;
            signimm_id_ex <= signimm_id;
            pcplus4_id_ex <= pcplus4_if_id;
            rs_id_ex <= rs_id;
            rt_id_ex <= rt_id;
            rd_id_ex <= instr_if_id[15:11];
        end

    // ALU inputs after forwarding
    mux3 #(32) fwdamux(srca_id_ex, result_wb, aluout_ex_mem,
                        forward_a, srca_fwd);

    mux3 #(32) fwdbmux(srcb_id_ex, result_wb, aluout_ex_mem,
                        forward_b, srcb_fwd);

    mux2 #(32) srcbmux(srcb_fwd, signimm_id_ex,
                        alusrc_id_ex, srcb_alu);

    alu alu(srca_fwd, srcb_alu, alucontrol_id_ex,
            aluout_ex, zero_ex);

    mux2 #(5) wrmux_ex(rt_id_ex, rd_id_ex,
                        regdst_id_ex, writereg_ex_wire);

    // EX/MEM pipeline register
    always @(posedge clk or posedge reset)
        if (reset) begin
            memtoreg_ex_mem <= 0;
            memwrite_ex_mem <= 0;
            regwrite_ex_mem <= 0;
            aluout_ex_mem <= 32'b0;
            writedata_ex_mem <= 32'b0;
            writereg_ex_mem <= 5'b0;
        end else begin
            memtoreg_ex_mem <= memtoreg_id_ex;
            memwrite_ex_mem <= memwrite_id_ex;
            regwrite_ex_mem <= regwrite_id_ex;
            aluout_ex_mem <= aluout_ex;
            writedata_ex_mem <= srcb_fwd;
            writereg_ex_mem <= writereg_ex_wire;
        end

    // MEM/WB pipeline register
    always @(posedge clk or posedge reset)
        if (reset) begin
            memtoreg_mem_wb <= 0;
            regwrite_mem_wb <= 0;
            aluout_mem_wb <= 32'b0;
            readdata_mem_wb <= 32'b0;
            writereg_mem_wb <= 5'b0;
        end else begin
            memtoreg_mem_wb <= memtoreg_ex_mem;
            regwrite_mem_wb <= regwrite_ex_mem;
            aluout_mem_wb <= aluout_ex_mem;
            readdata_mem_wb <= readdata;
            writereg_mem_wb <= writereg_ex_mem;
        end

endmodule
