`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: CMP
// Description: operand comparator used by beq / bne in the D stage.
//////////////////////////////////////////////////////////////////////////////////
module CMP(
    input  wire [31:0] inputA,
    input  wire [31:0] inputB,
    input  wire [5:0]  type,
	 input  wire [31:0] jtl_relative,
	 input  wire [15:0] imm16,
    output wire        zero
    );

parameter BEQ = 6'b000111,
          BNE = 6'b001000,
			 BGEZALL = 6'b011011,
			 BLEZALC = 6'b100001,
			 BONALL = 6'b100100,
			 BLTZALX = 6'b100110,
			 BSVEALL = 6'b101010,
			 JTL		= 6'b101101,
			 CJOC		= 6'b110001,
			 BLOC		= 6'b110100,
			 BLEZALS = 6'b110111,
			 BOVC		= 6'b111000;
			 
wire signed [32:0] bonall_sum = $signed({inputA[31], inputA}) + $signed({inputB[31], inputB});
wire [31:0] bsveall_smaller = ($signed(inputA) < $signed(inputB)) ? inputA : inputB;
wire [7:0] cjoc_window = (inputA >> imm16[2:0]);
wire signed [32:0] bovc_sum = $signed({inputA[31], inputA}) + $signed({inputB[31], inputB});

integer i;
reg [5:0] bloc_count;
reg bloc_found;


assign zero = ((type == BEQ) && (inputA == inputB)) ? 1'b1 :
              ((type == BNE) && (inputA != inputB)) ? 1'b1 :
				  ((type == BGEZALL) && ($signed(inputA) >= 32'sd0)) ? 1'b1 :
				  ((type == BLEZALC) && ($signed(inputA) <= 32'sd0)) ? 1'b1 :
				  ((type == BONALL) && (bonall_sum == 0)) ? 1'b1 :
				  ((type == BLTZALX) && ($signed(inputA) < 0)) ? 1'b1 :
				  ((type == BSVEALL) && (~bsveall_smaller[0])) ? 1'b1 :
				  ((type == JTL) && (jtl_relative < inputA + inputB)) ? 1'b1 :
				  ((type == CJOC) && (cjoc_window > 8'd21)) ? 1'b1 :
				  ((type == BLOC) && (bloc_count > inputB[5:0])) ? 1'b1 :
				  ((type == BLEZALS) && ($signed(inputA) <= 0)) ? 1'b1 :
				  ((type == BOVC) && (bovc_sum[32] != bovc_sum[31])) ? 1'b1 : // bovc 有加法溢出
              1'b0;

always @(*) begin
	bloc_found = 0;
	bloc_count = 0;
	for (i = 31; i >= 0; i = i - 1) begin
		if (~bloc_found && inputA[i] == 1'b1) bloc_count = bloc_count + 1;
		else bloc_found = 1;
	end
end

endmodule
