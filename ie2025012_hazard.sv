module hazard_unit(input [4:0] rs_id, rt_id,
                   input [4:0] rs_ex, rt_ex,
                   input [4:0] writereg_ex, writereg_mem,
                   input regwrite_ex, regwrite_mem,
                   input memtoreg_ex,
                   input pcsrc, jump,
                   output stall,
                   output flush_ex);

    wire lw_stall;

    // load-use hazard: the instruction in ID needs the load result
    assign lw_stall = memtoreg_ex &
                      ((writereg_ex == rs_id) | (writereg_ex == rt_id));

    assign stall = lw_stall;
    assign flush_ex = pcsrc | jump;

endmodule

module forward_unit(input [4:0] rs_ex, rt_ex,
                    input [4:0] writereg_mem, writereg_wb,
                    input regwrite_mem, regwrite_wb,
                    output reg [1:0] forward_a,
                    output reg [1:0] forward_b);

    always @(*) begin
        forward_a = 2'b00;
        forward_b = 2'b00;

        // EX/MEM has priority over MEM/WB
        if (regwrite_mem & (writereg_mem != 5'b0) & (writereg_mem == rs_ex))
            forward_a = 2'b10;

        if (regwrite_mem & (writereg_mem != 5'b0) & (writereg_mem == rt_ex))
            forward_b = 2'b10;

        if (regwrite_wb & (writereg_wb != 5'b0)
                        & (writereg_wb == rs_ex)
                        & ~(regwrite_mem & (writereg_mem != 5'b0)
                        & (writereg_mem == rs_ex)))
            forward_a = 2'b01;

        if (regwrite_wb & (writereg_wb != 5'b0)
                        & (writereg_wb == rt_ex)
                        & ~(regwrite_mem & (writereg_mem != 5'b0)
                        & (writereg_mem == rt_ex)))
            forward_b = 2'b01;
    end

endmodule
