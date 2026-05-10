module testbench();

    logic clk = 0;
    logic reset;

    logic [31:0] pc, instr;
    logic memwrite;
    logic [31:0] aluout, writedata, readdata;

    logic [1:0] dfs_mode;
    logic clk_enable;
    logic [31:0] total_cycles, active_ticks, idle_ticks;

    logic [31:0] imem[0:63];
    logic [31:0] dmem[0:63];

    mips dut(clk, reset,
             pc, instr,
             memwrite,
             aluout, writedata, readdata,
             dfs_mode, clk_enable,
             total_cycles, active_ticks, idle_ticks);

    // simple word-addressed memories
    assign instr    = imem[pc[31:2]];
    assign readdata = dmem[aluout[31:2]];

    always #5 clk = ~clk;

    always_ff @(posedge clk)
        if (memwrite)
            dmem[aluout[31:2]] <= writedata;

    integer i;

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, testbench);

        reset = 1;
        $readmemh("ie2025012_memfile.dat", imem);

        // clear data memory before loading the test values
        for (i = 0; i < 64; i = i + 1)
            dmem[i] = 0;

        dmem[0] = 32'd5;
        dmem[1] = 32'd10;
        dmem[2] = 32'd15;
        dmem[3] = 32'd20;

        #10 reset = 0;

        // stop after a fixed time and print the DFS counters
        #500 begin
            $display("-------------------------------");
            $display("DFS Performance Report");
            $display("-------------------------------");
            $display("Total cycles : %0d", total_cycles);
            $display("Active ticks : %0d", active_ticks);
            $display("Idle ticks   : %0d", idle_ticks);
            $display("Eff. freq    : %0.1f%%",
                     100.0 * active_ticks / total_cycles);
            $display("DFS mode     : %0d  (2=FULL 1=MED 0=LOW)", dfs_mode);
            $display("-------------------------------");
            $finish;
        end
    end

endmodule
