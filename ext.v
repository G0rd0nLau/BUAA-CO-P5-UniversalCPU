`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: ext
// Description: 16-bit immediate extender. EXTop=1 sign-extends, 0 zero-extends.
//////////////////////////////////////////////////////////////////////////////////
module EXT(
    input  wire [15:0] imm16,
    input  wire        EXTop,
    output wire [31:0] ext32
    );

assign ext32 = EXTop ? {{16{imm16[15]}}, imm16} : {16'b0, imm16};

endmodule
