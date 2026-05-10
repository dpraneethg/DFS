module perf_monitor(input clk, reset,
                    input clk_enable,
                    output reg [31:0] total_cycles,
                    output reg [31:0] active_ticks,
                    output reg [31:0] idle_ticks);

    // counted on the ungated clock so skipped ticks are visible
    always @(posedge clk or posedge reset)
        if (reset) begin
            total_cycles <= 0;
            active_ticks <= 0;
            idle_ticks <= 0;
        end else begin
            total_cycles <= total_cycles + 1;
            if (clk_enable) active_ticks <= active_ticks + 1;
            else idle_ticks <= idle_ticks + 1;
        end

endmodule
