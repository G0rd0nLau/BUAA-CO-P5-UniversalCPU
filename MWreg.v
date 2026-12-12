`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    15:28:22 11/20/2026 
// Design Name: 
// Module Name:    MWreg 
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
module MWreg(
    input clk,
    input reset,
    input MW_en,
    input MW_clear,
    input [31:0] M_Instr,
    input [31:0] M_PCplus8,
    input [31:0] M_PC,
    input [4:0] M_A3,
    input [31:0] M_outputA,
    input [31:0] M_data,
	 input [31:0] M_RegWriteData,
    output reg [31:0] W_Instr,
    output reg [31:0] W_PCplus8,
    output reg [31:0] W_PC,
    output reg [4:0] W_A3,
    output reg [31:0] W_outputA,
    output reg [31:0] W_data,
	 output reg [31:0] W_RegWriteData
    );

always @(posedge clk) begin
	if (reset | MW_clear) begin
		W_Instr <= 32'h00000000;
		W_PCplus8 <= 32'h00000000;
		W_PC <= 32'h00000000;
		W_A3 <= 5'b00000;
		W_outputA <= 32'h00000000;
		W_data <= 32'h00000000;
		W_RegWriteData <= 32'h00000000;
	end
	else begin
		if (MW_en) begin
			W_Instr <= M_Instr;
			W_PCplus8 <= M_PCplus8;
			W_PC <= M_PC;
			W_A3 <= M_A3;
			W_outputA <= M_outputA;
			W_data <= M_data;
			W_RegWriteData <= M_RegWriteData;
		end
	end
end

endmodule
