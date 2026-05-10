module workload_detector(input clk, reset,
                         input stall,
                         input bubble,
                         input nop_instr,
                         output reg [1:0] load_level);

    reg [7:0] window;
    wire [3:0] waste_count;
    wire wasted;

    // stalls, bubbles and NOPs are treated as wasted cycles
    assign wasted = stall | bubble | nop_instr;

    always @(posedge clk or posedge reset)
        if (reset) window <= 8'b0;
        else window <= {window[6:0], wasted};

    assign waste_count = window[0] + window[1] + window[2] + window[3]
        + window[4] + window[5] + window[6] + window[7];

    // fewer wasted cycles means the pipeline can run faster
    always @(*)
        if (waste_count <= 2) load_level = 2'b10;
        else if (waste_count <= 5) load_level = 2'b01;
        else load_level = 2'b00;

endmodule

module dfs_controller(input clk, reset,
                      input [1:0] load_level,
                      output reg clk_enable,
                      output reg [1:0] mode);

    localparam FULL = 2'b10;
    localparam MED = 2'b01;
    localparam LOW = 2'b00;
    localparam HYST_CYCLES = 4;

    reg [2:0] hyst_count;
    reg [1:0] pending;
    reg [1:0] skip_count;

    wire [1:0] period;
    // period is stored as max skip_count value
    assign period = (mode == FULL) ? 2'd0 :
        (mode == MED) ? 2'd1 :
        2'd3;

    // wait for the level to stay steady before changing modes
    always @(posedge clk or posedge reset)
        if (reset) begin
            mode <= FULL;
            pending <= FULL;
            hyst_count <= 0;
        end else begin
            if (load_level != pending) begin
                pending <= load_level;
                hyst_count <= 0;
            end else if (hyst_count == HYST_CYCLES - 1) begin
                mode <= pending;
                hyst_count <= 0;
            end else
                hyst_count <= hyst_count + 1;
        end

    // enable only one tick in each selected period
    always @(posedge clk or posedge reset)
        if (reset) skip_count <= 0;
        else if (skip_count == period) skip_count <= 0;
        else skip_count <= skip_count + 1;

    always @(*)
        clk_enable = (skip_count == 0);

endmodule

module clk_gate(input clk,
                input clk_enable,
                output gated_clk);

    reg latched_enable;

    // latch enable while clock is low to avoid glitches
    always @(clk or clk_enable)
        if (~clk) latched_enable <= clk_enable;

    assign gated_clk = clk & latched_enable;

endmodule
