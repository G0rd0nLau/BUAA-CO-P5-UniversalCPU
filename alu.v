`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: alu
// Description: 32-bit ALU. The operation code (Type) is decoded by controller.v.
//              inputA = rs, inputB = rt (or the extended immediate when ALUsrc=1),
//              shamt  = instruction[10:6] for the sll / srl / sra group.
//////////////////////////////////////////////////////////////////////////////////
module ALU(
    input  wire [31:0] inputA,
    input  wire [31:0] inputB,
    input  wire [4:0]  shamt,
	 input  wire [15:0] imm16,
    input  wire [5:0]  type,
    output reg  [31:0] outputA
    );

parameter ADDU  	= 6'b000000,
          SUBU  	= 6'b000001,
          ADDIU 	= 6'b000010,
          XORI  	= 6'b000011,
          LUI   	= 6'b000100,
          LW    	= 6'b000101,
          SW    	= 6'b000110,
          ORI   	= 6'b001101,
          ANDO  	= 6'b001110,
          ORO   	= 6'b001111,
          XORO  	= 6'b010000,
          NORO  	= 6'b010001,
          ANDI  	= 6'b010010,
          SLL   	= 6'b010011,
          SRL   	= 6'b010100,
          SRA   	= 6'b010101,
          SLLV  	= 6'b010110,
          SRLV  	= 6'b010111,
          SRAV  	= 6'b011000,
          SLT   	= 6'b011001,
          SLTU  	= 6'b011010,
			 CCO	 	= 6'b011100,
			 LWSO	 	= 6'b011101,
			 CMCO  	= 6'b011110,
			 LRM   	= 6'b100010,
			 SWC	 	= 6'b100011,
			 LHOGEZ 	= 6'b100101,
			 ADDEI 	= 6'b100111,
			 LBGET 	= 6'b101000,
			 FZ 		= 6'b101001,
			 LWREV 	= 6'b101011,
			 XE		= 6'b101100,
			 LWOC		= 6'b101110,
			 ADDOI	= 6'b101111,
			 CCC		= 6'b110000,
			 CCS		= 6'b110010,
			 DSC		= 6'b110011,
			 LHP		= 6'b110101,
			 TADDU	= 6'b110110,
			 BOVC 	= 6'b111000,
			 LWEO		= 6'b111001;
			 
integer i;
reg [31:0] cco_count;
reg [31:0] cco_data;

reg [31:0] cmco_len;
reg [31:0] cmco_best;

reg [4:0]  swc_amount;

reg [31:0] addei_extended;
reg signed [32:0] addei_sum;

reg [31:0] fz_result;
reg [31:0] fz_remaining;

reg [31:0] addoi_neg;
reg [31:0] addoi_mag;

reg ccc_stop_rs;
reg ccc_stop_rt;
integer ccc_zeros;
integer ccc_ones;

reg signed [31:0] dsc_ari_rst;

always @(*) begin
    case (type)
    ADDU, ADDIU, LW, SW : outputA = inputA + inputB;
    SUBU                : outputA = inputA - inputB;
    XORI, XORO          : outputA = inputA ^ inputB;
    ORI,  ORO           : outputA = inputA | inputB;
    ANDO, ANDI          : outputA = inputA & inputB;
    NORO                : outputA = ~(inputA | inputB);
    LUI                 : outputA = inputB << 16;
    SLL                 : outputA = inputB << shamt;
    SRL                 : outputA = inputB >> shamt;
    SRA                 : outputA = $signed(inputB) >>> shamt;
    SLLV                : outputA = inputB << inputA[4:0];
    SRLV                : outputA = inputB >> inputA[4:0];
    SRAV                : outputA = $signed(inputB) >>> inputA[4:0];
    SLT                 : outputA = ($signed(inputA) < $signed(inputB)) ? 32'd1 : 32'd0;
    SLTU                : outputA = (inputA < inputB) ? 32'd1 : 32'd0;
	 CCO : begin
			cco_data = inputA & inputB;
			cco_count = 0;
			for (i = 0; i < 32; i = i + 1) cco_count = cco_count + cco_data[i];
			outputA = cco_count;
	 end
	 LWSO : outputA = inputA + inputB;
    CMCO : begin
			cmco_len = 0;
			cmco_best = 0;
			for (i = 31; i >= 0; i = i - 1) begin
				cmco_len = (inputA[i]) ? cmco_len + 1 : 31'd0;
				cmco_best = (cmco_len > cmco_best) ? cmco_len : cmco_best;
			end
			outputA = cmco_best;
	 end
	 LRM : outputA = inputA + inputB;
	 SWC : begin
		swc_amount = inputB[4:0];
		if (swc_amount == 5'd0) outputA = inputA;
		else if (swc_amount[0] == 1'b1) outputA = (inputA << swc_amount) | (inputA >> (32-swc_amount));
		else if (swc_amount[0] == 1'b0) outputA = (inputA >> swc_amount) | (inputA << (32-swc_amount));
	 end
	 LHOGEZ : outputA = inputA + inputB;
	 ADDEI : begin
		addei_extended = {16'hffff, inputB[15:0]};
		addei_sum = $signed({inputA[31], inputA}) + $signed({1'b1, addei_extended});
		if (addei_sum[32] == addei_sum[31]) outputA = addei_sum[31:0];
		else outputA = addei_extended;
	 end
	 LBGET : outputA = inputA + inputB;
	 FZ : begin
		fz_result = inputA;
		fz_remaining = inputB;
		for (i = 0; i < 32; i = i + 1) begin
			if (~fz_result[i] && fz_remaining != 0) begin
				fz_result[i] = 1'b1;
				fz_remaining = fz_remaining - 1;
			end
			outputA = fz_result;
		end
	 end
	 LWREV : outputA = inputA + inputB;
	 XE : outputA = inputA ^ (inputB & 32'h55555555);
	 LWOC : outputA = inputA + (inputB << 2);
	 ADDOI : begin
		addoi_neg = -(inputA + inputB);
		addoi_mag = (addoi_neg[31]) ? (-addoi_neg) : addoi_neg;
		outputA = {addoi_neg[31], addoi_mag[30:0]};
	 end
	 CCC : begin
		ccc_zeros = 0;
		ccc_ones = 0;
		ccc_stop_rs = 0;
		ccc_stop_rt = 0;
		for (i = 31; i >= 0; i = i - 1) begin
			if (~ccc_stop_rs && ~inputA[i]) ccc_zeros = ccc_zeros + 1;
			else ccc_stop_rs = 1;
			if (~ccc_stop_rt && inputB[i]) ccc_ones = ccc_ones + 1;
			else ccc_stop_rt = 1;
		end
		if (ccc_zeros > ccc_ones) outputA = {inputA[31:16], inputB[15:0]};
		else outputA = {inputB[31:16], inputA[15:0]};
	 end
	 CCS : outputA = inputA + inputB;
	 DSC : begin
		dsc_ari_rst = ($signed(inputB) >>> imm16[4:0]);
		outputA = ((inputB << imm16[15:11]) ^ dsc_ari_rst);
	 end
	 LHP : outputA = inputA + (inputB << 2);
	 TADDU : outputA = inputA + inputB;
	 BOVC : outputA = inputA;
	 LWEO : outputA = inputA + inputB;
	 default : outputA = 32'h00000000;   // j / jal / jr / jalr / nop
    endcase
end

endmodule
