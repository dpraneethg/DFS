module controller(input [5:0] op, funct,
                  output memtoreg, memwrite,
                  output branch, alusrc,
                  output regdst, regwrite,
                  output jump,
                  output [2:0] alucontrol);

    wire [1:0] aluop;

    maindec md(op,
               memtoreg, memwrite, branch,
               alusrc, regdst, regwrite, jump,
               aluop);

    aludec ad(funct, aluop, alucontrol);

endmodule

module maindec(input [5:0] op,
               output memtoreg, memwrite,
               output branch, alusrc,
               output regdst, regwrite,
               output jump,
               output [1:0] aluop);

    reg [8:0] controls;

    // packed control word keeps the opcode table compact
    assign {regwrite, regdst, alusrc,
            branch, memwrite,
            memtoreg, jump, aluop} = controls;

    always @(*)
        case(op)
            6'b000000: controls = 9'b110000010;
            6'b100011: controls = 9'b101001000;
            6'b101011: controls = 9'b001010000;
            6'b000100: controls = 9'b000100001;
            6'b001000: controls = 9'b101000000;
            6'b000010: controls = 9'b000000100;
            default: controls = 9'bxxxxxxxxx;
        endcase

endmodule

module aludec(input [5:0] funct,
              input [1:0] aluop,
              output reg [2:0] alucontrol);

    // aluop handles memory/branch cases, funct handles R-type
    always @(*)
        case(aluop)
            2'b00: alucontrol = 3'b010;
            2'b01: alucontrol = 3'b110;
            default: case(funct)
                6'b100000: alucontrol = 3'b010;
                6'b100010: alucontrol = 3'b110;
                6'b100100: alucontrol = 3'b000;
                6'b100101: alucontrol = 3'b001;
                6'b101010: alucontrol = 3'b111;
                default: alucontrol = 3'bxxx;
            endcase
        endcase

endmodule
