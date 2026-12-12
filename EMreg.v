`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    15:25:34 11/20/2026 
// Design Name: 
// Module Name:    EMreg 
// Project Name: 
// Target Devices: 
// Tool versions: 
// Description: 
//
// Dependencies: 
//
// Revision: 
// Revision 0.01 - File Created
// Additional Comments: 
//
//////////////////////////////////////////////////////////////////////////////////
module EMreg(
    input clk,
    input reset,
    input EM_en,
    input EM_clear,
    input [31:0] E_Instr,
    input [31:0] E_PCplus8,
    input [31:0] E_PC,
    input [31:0] E_outputA,
    input [31:0] E_RD2,
    input [4:0] E_A3,
    output reg [31:0] M_Instr,
    output reg [31:0] M_PCplus8,
    output reg [31:0] M_PC,
    output reg [31:0] M_outputA,
    output reg [31:0] M_RD2,
    output reg [4:0] M_A3
    );

always @(posedge clk) begin
	if (reset | EM_clear) begin
		M_Instr <= 32'h00000000;
		M_PCplus8 <= 32'h00000000;
		M_PC <= 32'h00000000;
		M_outputA <= 32'h00000000;
		M_RD2 <= 32'h00000000;
		M_A3 <= 5'b00000;
	end
	else begin
		if (EM_en) begin
			M_Instr <= E_Instr;
			M_PCplus8 <= E_PCplus8;
			M_PC <= E_PC;
			M_outputA <= E_outputA;
			M_RD2 <= E_RD2;
			M_A3 <= E_A3;
		end
	end
end

endmodule
