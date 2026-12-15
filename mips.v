`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: mips
// Description: single-cycle MIPS CPU top level (fixed port list for the OJ).
//   IM base 0x00003000 (16KiB), DM base 0x00000000 (12KiB).
//   Synchronous reset.
//////////////////////////////////////////////////////////////////////////////////
// ------------------------- 5-stage pipeline naming -------------------------
// stage 1  instruction fetch  (F)
// stage 2  instruction decode (D)
// stage 3  execute            (E)
// stage 4  memory access      (M)
// stage 5  write back         (W)
// --------------------------------------------------------------------------

module mips(
    input wire clk,
    input wire reset
    );
	 
// --------------------- wires of each pipeline stage ------------------------
	
// --------------------------- F zone ---------------------------
// ----- PC & NPC -----
wire	[31:0]	F_PC;
wire	[31:0]	F_NPC;
wire	[31:0]	F_PCplus8; // PC+8: the value written to $31 by jal / jalr

// ----- IM -----
wire	[31:0]	F_Instr;

// --------------------------- D zone ---------------------------

// pipeline registers: F -> D
wire	[31:0] 	D_PCplus8;
wire	[31:0] 	D_PC;

// D Controller
wire	D_RegDst;
wire 	[2:0] D_NPC_sel;
wire 	D_EXTop;
wire	D_RegRa;
wire	[5:0]	D_type;
wire	[3:0] D_t_rs;
wire	[3:0] D_t_rt;
wire	[3:0] D_t;

// D Instruction
// every stage decodes the instruction again so that the forwarding and
// stall logic can look at rs / rt / rd of the instruction in that stage
wire	[31:0] 	D_Instr;
wire	[5:0] 	D_OpCode;
wire	[4:0]		D_rs;

wire	[4:0]		D_rt;
wire	[4:0]		D_rd;
wire	[4:0]	 	D_shamt;
wire	[5:0]		D_Funct;
wire	[15:0]	D_imm16;
wire 	[25:0] 	D_imm26;

// GRF(R)
wire	[4:0] 	D_A1;
wire	[4:0]		D_A2;
wire	[4:0]		D_A3;
wire	[31:0]	D_RD1;
wire	[31:0]	D_RD2;

// EXT
wire	[31:0]	D_ext32;

// CMP
wire 	D_zero;

// --------------------------- E zone ---------------------------

// pipeline registers: D -> E
wire 	[31:0] 	E_PCplus8;
wire 	[31:0] 	E_PC;
wire 	[31:0] 	E_RD1;
wire 	[31:0] 	E_RD2;
wire 	[4:0] 	E_A3;
wire 	[31:0] 	E_ext32;

// E Controller
wire	[1:0]    E_ALUsrc;
wire	[5:0] 	E_type;
wire	[3:0] 	E_t_rs;
wire	[3:0] 	E_t_rt;
wire	[3:0] 	E_t;

// E Instruction
wire 	[31:0]	E_Instr;
wire 	[5:0] 	E_OpCode;
wire	[4:0] 	E_rs;
wire 	[4:0] 	E_rt;
wire 	[4:0] 	E_rd;
wire 	[4:0] 	E_shamt;
wire 	[5:0] 	E_Funct;
wire 	[15:0] 	E_imm16;
wire 	[25:0] 	E_imm26;

// ALU
wire 	[31:0] 	E_inputA;
wire 	[31:0] 	E_inputB;
wire 	[31:0] 	E_outputA;

// --------------------------- M zone ---------------------------

// pipeline registers: E -> M
wire 	[31:0] 	M_PCplus8;
wire 	[31:0] 	M_PC;
wire 	[31:0] 	M_outputA;
wire 	[31:0] 	M_RD2;
wire 	[4:0] 	M_A3;
wire  [31:0]   M_RegWriteData;

// M Controller
wire 	M_MemWrite;
wire 	[5:0] 	M_type;
wire 	[3:0] 	M_t_rs;
wire 	[3:0] 	M_t_rt;
wire 	[3:0] 	M_t;

// M Instruction
wire 	[31:0] 	M_Instr;
wire 	[5:0] 	M_OpCode;
wire 	[4:0] 	M_rs;
wire 	[4:0] 	M_rt;
wire 	[4:0] 	M_rd;
wire 	[4:0] 	M_shamt;
wire 	[5:0] 	M_Funct;
wire 	[15:0] 	M_imm16;
wire 	[25:0] 	M_imm26;

// DM
wire 	[31:0] 	M_addr;
wire 	[31:0] 	M_WD_Mem;
wire 	[31:0] 	M_data;

// --------------------------- W zone ---------------------------
// pipeline registers: M -> W
wire 	[31:0] 	W_PCplus8;
wire 	[31:0] 	W_PC;
wire 	[31:0] 	W_outputA;
wire 	[31:0] 	W_data;
wire  [31:0]   W_RegWriteData;

// W Controller
wire 	W_MemtoReg;
wire 	W_RegWrite;
wire 	W_PCtoReg;
wire 	[5:0] W_type;
wire 	[3:0] W_t_rs;
wire 	[3:0] W_t_rt;
wire 	[3:0] W_t;

// W Instruction
wire 	[31:0] 	W_Instr;
wire 	[5:0] 	W_OpCode;
wire 	[4:0] 	W_rs;
wire 	[4:0] 	W_rt;
wire 	[4:0] 	W_rd;
wire 	[4:0] 	W_shamt;
wire 	[5:0] 	W_Funct;
wire 	[15:0] 	W_imm16;
wire 	[25:0] 	W_imm26;

// GRF(W)
wire 	[4:0] 	W_A3;
wire 	[31:0] 	W_WD_Reg;

// ------------------------ forwarding and stall signals ---------------------
// ------------------------------ forwarding --------------------------------
// corrected (forwarded) operand values
wire 	[31:0] 	D_fixedRD1;
wire 	[31:0] 	D_fixedRD2;
wire 	[31:0] 	E_fixedRD1;
wire 	[31:0] 	E_fixedRD2;
wire 	[31:0] 	M_fixedRD2;

// tuse and tnew
wire 	[3:0] D_t_rsuse;
wire 	[3:0] D_t_rtuse;
wire 	[3:0] D_t_new;

wire 	[3:0] E_t_rsuse;
wire 	[3:0] E_t_rtuse;
wire 	[3:0] E_t_new;

wire 	[3:0] M_t_rsuse;
wire 	[3:0] M_t_rtuse;
wire 	[3:0] M_t_new;

wire 	[3:0] W_t_rsuse;
wire 	[3:0] W_t_rtuse;
wire 	[3:0] W_t_new;

// isPCplus8
// is the forwarding source the link value PC+8 ?
wire 	E_isPCplus8;
wire 	M_isPCplus8;

// forward
// forwarding data paths (15 in total)
wire 	D_RD1_from_E_PCplus8;
wire 	D_RD2_from_E_PCplus8;
    
wire D_RD1_from_M_PCplus8;
wire D_RD2_from_M_PCplus8;
wire E_RD1_from_M_PCplus8;
wire E_RD2_from_M_PCplus8;
    
wire D_RD1_from_M;
wire D_RD2_from_M;
wire E_RD1_from_M;
wire E_RD2_from_M;
   
wire D_RD1_from_W;
wire D_RD2_from_W;
wire E_RD1_from_W;
wire E_RD2_from_W;
wire M_RD2_from_W;

// stall /////////////////////////////////
// pipeline register enables / clears
wire PC_en;
wire FD_en;
wire DE_en;
wire EM_en;
wire MW_en;

wire FD_clear;
wire DE_clear;
wire EM_clear;
wire MW_clear;

// stall
// stall detected in the D stage
wire D_stall;

// DEFINE JTL

wire [31:0] jtl_relative;
wire [31:0] jtl_register_sum;

// ------------------------------- modules ----------------------------------

// --------------------------- F zone ---------------------------
PC PC (
	.clk(clk),
	.reset(reset),
	.PC_en(PC_en),
	.NPC(F_NPC),
	.PC(F_PC)
);

NPC NPC (
	.F_PC(F_PC),
	.NPC_sel(D_NPC_sel),
	.zero(D_zero),
	.imm16(D_imm16),
	.imm26(D_imm26),
	.jtl_relative(jtl_relative), // for jtl
	.jtl_register_sum(jtl_register_sum), // for jtl
	.GRF(D_fixedRD1),
	.BLTZALX_RD2(D_fixedRD2), // for bltzalx
	.npc(F_NPC)
);

IM IM (
	.addr(F_PC),
	.data(F_Instr)
);

FDreg FDreg (
	.clk(clk),
	.reset(reset),
	.FD_en(FD_en),
	.FD_clear(FD_clear),
	.F_Instr(F_Instr),
	.F_PCplus8(F_PCplus8),
	.F_PC(F_PC),
	.D_Instr(D_Instr),
	.D_PCplus8(D_PCplus8),
	.D_PC(D_PC)
);

// --------------------------- D zone ---------------------------

assign jtl_relative = F_PC + ({{16{D_imm16[15]}}, D_imm16} << 2);
assign jtl_register_sum = D_fixedRD1 + D_fixedRD2;

Controller DController (
	.OpCode(D_OpCode),
	.Funct(D_Funct),
	.RegDst(D_RegDst),
	.NPC_sel(D_NPC_sel),
	.EXTop(D_EXTop),
	.RegRa(D_RegRa),
	.Type(D_type), 
	.t_rs(D_t_rs), 
	.t_rt(D_t_rt), 
	.t(D_t)
);

GRF GRF (
	.clk(clk), 
	.reset(reset), 
	.WE(W_RegWrite),
	.WPC(W_PC),
	.A1(D_A1), 
	.A2(D_A2),
   .A3(W_A3), 
	.WD(W_WD_Reg), 
	.RD1(D_RD1), 
	.RD2(D_RD2)
);
EXT EXT (
	.imm16(D_imm16), 
	.EXTop(D_EXTop), 
	.ext32(D_ext32)
);
    // note: the CMP inputs are the corrected values D_fixedRD1 / D_fixedRD2
CMP CMP (
	.inputA(D_fixedRD1), 
	.inputB(D_fixedRD2),
	.jtl_relative(jtl_relative), // jtl
	.imm16(D_imm16),
	.type(D_type), 
	.zero(D_zero)
);
    // note: the DE register latches D_fixedRD1 / D_fixedRD2, not the raw read data
	 
wire [4:0] D_fixed_A3 = (D_type == 6'b100001 && ~D_zero) ? 5'b00000 : // blezalc
								(D_type == 6'b110001 && ~D_zero) ? 5'b00000 : // cjoc
								(D_type == 6'b110011) ? D_rs : // dsc
								(D_type == 6'b111000 && ~D_zero) ? 5'b00000 : // bovc
								D_A3;

DEreg DEreg (
	.clk(clk), 
	.reset(reset), 
	.DE_en(DE_en), 
	.DE_clear(DE_clear),
	.D_Instr(D_Instr), 
	.D_PCplus8(D_PCplus8), 
	.D_PC(D_PC),
	.D_RD1(D_fixedRD1), 
	.D_RD2(D_fixedRD2), 
	.D_A3(D_fixed_A3), 
	.D_ext32(D_ext32),
	.E_Instr(E_Instr), 
	.E_PCplus8(E_PCplus8), 
	.E_PC(E_PC),
	.E_RD1(E_RD1), 
	.E_RD2(E_RD2), 
	.E_A3(E_A3), 
	.E_ext32(E_ext32)
);

// --------------------------- E zone ---------------------------
Controller EController (
	.OpCode(E_OpCode), 
	.Funct(E_Funct), 
	.ALUsrc(E_ALUsrc),
	.Type(E_type), 
	.t_rs(E_t_rs), 
	.t_rt(E_t_rt), 
	.t(E_t)
);

ALU ALU (
	.inputA(E_inputA),
	.inputB(E_inputB),
	.shamt(E_shamt),
	.imm16(E_imm16),
	.type(E_type),
	.outputA(E_outputA)
);
    // note: the EM register latches the corrected value E_fixedRD2
EMreg EMreg (
	.clk(clk), 
	.reset(reset), 
	.EM_en(EM_en), 
	.EM_clear(EM_clear),
	.E_Instr(E_Instr), 
	.E_PCplus8(E_PCplus8), 
	.E_PC(E_PC),
	.E_outputA(E_outputA), 
	.E_RD2(E_fixedRD2), 
	.E_A3(E_A3),
	.M_Instr(M_Instr), 
	.M_PCplus8(M_PCplus8), 
	.M_PC(M_PC),
	.M_outputA(M_outputA), 
	.M_RD2(M_RD2), 
	.M_A3(M_A3)
);


// --------------------------- M zone ---------------------------
Controller MController (
	.OpCode(M_OpCode), 
	.Funct(M_Funct), 
	.MemWrite(M_MemWrite),
	.Type(M_type), 
	.t_rs(M_t_rs), 
	.t_rt(M_t_rt), 
	.t(M_t)
);

DM DM (
	.clk(clk), 
	.reset(reset), 
	.WE(M_MemWrite),
	.pc(M_PC),
	.addr(M_addr), 
	.WD(M_WD_Mem),
   .data(M_data)
);

wire M_is_lwso;
wire [31:0] M_lwso_sum;
wire M_lwso_overflow;

wire [31:0] M_fixed_data;
wire [4:0] M_fixed_A3;

wire [31:0] M_fwd_val;
wire M_is_lrm;

wire M_is_lhogez;
wire M_lhogez_count8;
wire [15:0] M_lhogez_halfword;
wire [15:0] M_lhogez_count;

wire M_is_lbget;
wire [7:0] M_lbget_data_byte;
wire M_lbget_judge;

wire M_is_lwrev;
wire [4:0] M_lwrev_addr;

wire M_is_lwoc;
wire M_lwoc_judge;
wire [4:0] M_lwoc_addr;

wire M_is_ccs;
wire [31:0] M_ccs_high_count;
wire [31:0] M_ccs_low_count;
wire [31:0] M_ccs_addr;

wire M_is_lhp;
wire [31:0] M_lhp_mixed;
integer i;
reg [31:0] M_lhp_addr;

wire M_is_bovc;
wire signed [32:0] M_bovc_sum;
wire M_bovc_judge;

wire M_is_lweo;
wire M_lweo_judge;

// =-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-

assign M_fixed_data = 	(M_is_lwso) ? M_lwso_sum : //lwso
								(M_is_lhogez && M_lhogez_count8) ? {16'b0, M_lhogez_halfword} :
								(M_is_lhogez && ~M_lhogez_count8) ? (M_PC + 32'd4) : // lhogez
								M_data;
								// 修正读取DM数据
								
assign M_fixed_A3 = 	(M_is_lwso && M_lwso_overflow) ? 5'd0 : // lwso
							(M_is_lrm) ? M_fixed_data[4:0] : // lrm
							(M_is_lhogez && ~M_lhogez_count8) ? 5'b11111 : // lhogez
							(M_is_lbget && M_lbget_judge) ? M_rs : // lbget
							(M_is_lwrev) ? M_lwrev_addr : // lwrev
							(M_is_lwoc && M_lwoc_judge) ? M_lwoc_addr : // lwoc
							(M_is_ccs) ? M_ccs_addr : // ccs
							(M_is_lhp) ? M_lhp_addr : // lhp
							(M_is_lweo && M_lweo_judge) ? 5'b11111 :
							M_A3;
								// 修正写入GRF寄存器编号。写入$zero无效相当于不写入。
							
assign M_RegWriteData = (M_is_lrm) ? M_fixedRD2 : // lrm保存旧GRF[rt]到待定寄存器
								(M_is_lbget && M_lbget_judge) ? {{24{M_lbget_data_byte[7]}}, M_lbget_data_byte} : // lbget judge
								(M_is_lbget && ~M_lbget_judge) ? {24'b0, M_lbget_data_byte} : // lbget ~judge
								(M_is_lwrev) ? {27'b0, M_rt} : // lwrev
								(M_is_lwoc) ? M_data : // lwoc
								(M_is_ccs) ? (M_data ^ M_fixedRD2) : // ccs
								(M_is_lhp) ? M_data : // lhp
								M_outputA;
								// 修正写入寄存器的值，适用于M级后计算出写入值的指令。
								
assign M_fwd_val = 	(M_is_lwso || M_type == 6'b000101 || M_is_lhogez) ? M_fixed_data : // lwso, lw, lhogez, lbget
							(M_is_lrm || M_is_lbget || M_is_lwrev || M_is_lwoc || M_is_ccs || M_is_lhp) ? M_RegWriteData :
							M_outputA;
								// M级前递值

// ----------------------------------------------------------

assign M_is_lwso = (M_type == 6'b011101) && (M_rt == 5'b11111);
assign M_lwso_sum = M_fixedRD2 + M_data;
assign M_lwso_overflow = (M_fixedRD2[31] == M_data[31]) && (M_lwso_sum[31] != M_fixedRD2[31]);

assign M_is_lrm = (M_type == 6'b100010);

assign M_is_lhogez = (M_type == 6'b100101);
assign M_lhogez_count8 = (M_lhogez_count > 8);
assign M_lhogez_halfword = M_addr[1] ? M_data[31:16] : M_data[15:0];
assign M_lhogez_count = 5'b00000 + M_lhogez_halfword[0]+M_lhogez_halfword[1]+M_lhogez_halfword[2]+M_lhogez_halfword[3]+
								M_lhogez_halfword[4]+M_lhogez_halfword[5]+M_lhogez_halfword[6]+M_lhogez_halfword[7]+
								M_lhogez_halfword[8]+M_lhogez_halfword[9]+M_lhogez_halfword[10]+M_lhogez_halfword[11]+
								M_lhogez_halfword[12]+M_lhogez_halfword[13]+M_lhogez_halfword[14]+M_lhogez_halfword[15];
								
assign M_is_lbget = (M_type == 6'b101000);
assign M_lbget_judge = (M_lbget_data_byte[7]);
assign M_lbget_data_byte = (M_data >> (M_outputA[1:0] * 8));

assign M_is_lwrev = (M_type == 6'b101011);
assign M_lwrev_addr = {1'b0, M_data[3:0]};

assign M_is_lwoc = (M_type == 6'b101110);
assign M_lwoc_judge = (~M_data[31]);
assign M_lwoc_addr = {1'b0, M_data[3:0]};

assign M_is_ccs = (M_type == 6'b110010);
assign M_ccs_high_count = 8'h0 + M_data[16] + M_data[17] + M_data[18] + M_data[19] +
									M_data[20] + M_data[21] + M_data[22] + M_data[23] +
									M_data[24] + M_data[25] + M_data[26] + M_data[27] +
									M_data[28] + M_data[29] + M_data[30] + M_data[31];
assign M_ccs_low_count = 8'h0 + 
									M_data[0] +	M_data[1] +	M_data[2] +	M_data[3] +	
									M_data[4] +	M_data[5] +	M_data[6] +	M_data[7] +	
									M_data[8] +	M_data[9] +	M_data[10] + M_data[11] +	
									M_data[12] + M_data[13] + M_data[14] + M_data[15];
assign M_ccs_addr = (M_ccs_high_count > M_ccs_low_count) ? 8'd31 : M_ccs_high_count;

assign M_is_lhp = (M_type == 6'b110101);
assign M_lhp_mixed = (M_data ^ M_fixedRD2);

always @(*) begin
	M_lhp_addr = 0;
	if (M_lhp_mixed == 0) M_lhp_addr = 0;
	else if (M_lhp_mixed[31:16] == M_lhp_mixed[15:0]) begin
		for (i = 0; i < 32; i = i + 1) begin
			if (M_lhp_mixed[i]) M_lhp_addr = i;
		end
	end
	else M_lhp_addr = 31;
end

assign M_is_bovc = (M_type == 6'b111000);
assign M_bovc_sum = $signed({M_outputA[31], M_outputA}) + $signed({M_fixedRD2[31], M_fixedRD2});
assign M_bovc_judge = (M_bovc_sum[32] != M_bovc_sum[31]);

assign M_is_lweo = (M_type == 6'b111001);
assign M_lweo_judge = (M_data[0]);

MWreg MWreg (
	.clk(clk), 
	.reset(reset), 
	.MW_en(MW_en), 
	.MW_clear(MW_clear),
	.M_Instr(M_Instr), 
	.M_PCplus8(M_PCplus8), 
	.M_PC(M_PC),
	.M_A3(M_fixed_A3), 
	.M_outputA(M_outputA), 
	.M_data(M_fixed_data),
	.M_RegWriteData(M_RegWriteData),
	.W_Instr(W_Instr), 
	.W_PCplus8(W_PCplus8), 
	.W_PC(W_PC),
	.W_A3(W_A3), 
	.W_outputA(W_outputA), 
	.W_data(W_data),
	.W_RegWriteData(W_RegWriteData)
);
    
// --------------------------- W zone ---------------------------
Controller WController (
	.OpCode(W_OpCode), 
	.Funct(W_Funct), 
	.MemtoReg(W_MemtoReg),
	.RegWrite(W_RegWrite), 
	.PCtoReg(W_PCtoReg), 
	.Type(W_type), 
	.t_rs(W_t_rs), 
	.t_rt(W_t_rt), 
	.t(W_t)
);

// --------------------------- wire assignments ----------------------------
// F zone ////////////////////////////////
    assign F_PCplus8 = F_PC + 32'h00000008;
    
    // D zone ////////////////////////////////
    assign D_OpCode = D_Instr[31:26];
    assign D_rs = D_Instr[25:21];
    assign D_rt = D_Instr[20:16];
    assign D_rd = D_Instr[15:11];
    assign D_shamt = D_Instr[10:6];
    assign D_Funct = D_Instr[5:0];
    assign D_imm16 = D_Instr[15:0];
    assign D_imm26 = D_Instr[25:0];
    
    assign D_A1 = D_rs;
    assign D_A2 = D_rt;
    assign D_A3 = (D_RegRa) ? 5'b11111 :
                  (D_RegDst) ? D_rd : D_rt;

    // E zone ////////////////////////////////
    assign E_OpCode = E_Instr[31:26];
    assign E_rs = E_Instr[25:21];
    assign E_rt = E_Instr[20:16];
    assign E_rd = E_Instr[15:11];
    assign E_shamt = E_Instr[10:6];
    assign E_Funct = E_Instr[5:0];
    assign E_imm16 = E_Instr[15:0];
    assign E_imm26 = E_Instr[25:0];
    
    // note: the ALU operands are the corrected values E_fixedRD1 / E_fixedRD2
    assign E_inputA = E_fixedRD1;
    assign E_inputB = (E_ALUsrc == 2'b01) ? E_ext32 : E_fixedRD2;
    
    // M zone ////////////////////////////////
    assign M_OpCode = M_Instr[31:26];
    assign M_rs = M_Instr[25:21];
    assign M_rt = M_Instr[20:16];
    assign M_rd = M_Instr[15:11];
    assign M_shamt = M_Instr[10:6];
    assign M_Funct = M_Instr[5:0];
    assign M_imm16 = M_Instr[15:0];
    assign M_imm26 = M_Instr[25:0];

    assign M_addr = M_outputA;
    // the store data is the corrected value M_fixedRD2 (forwarding from W)
    assign M_WD_Mem = M_fixedRD2;
    
    // W zone ////////////////////////////////
    assign W_OpCode = W_Instr[31:26];
    assign W_rs = W_Instr[25:21];
    assign W_rt = W_Instr[20:16];
    assign W_rd = W_Instr[15:11];
    assign W_shamt = W_Instr[10:6];
    assign W_Funct = W_Instr[5:0];
    assign W_imm16 = W_Instr[15:0];
    assign W_imm26 = W_Instr[25:0];
    
    assign W_WD_Reg = (W_PCtoReg) ? W_PCplus8 :
                      (W_MemtoReg) ? W_data : W_RegWriteData;

// --------------------------- W stage data forwarding ----------------------
// A real five-stage MIPS forwards the write-back data as soon as the producer
// reaches W.  RegWrite plus a non-zero destination are the only conditions:
// W_WD_Reg already holds the final value (ALU result, load data, PC+8, ...),
// so it can feed the D / E / M operands without any extra stall.
    wire        W_fwd_en;
    wire [31:0] W_fwd_val;

    assign W_fwd_en  = W_RegWrite && (W_A3 != 5'b00000);
    assign W_fwd_val = W_WD_Reg;
    
// --------------------------- forwarding and stall ------------------------

// forward ///////////////////////////////
    // fixed data
    // priority when several sources match: E > M > W
	 // 转发，将上一层指令刚修改过的结果转发给下一层，并判断信号来源MUX
    assign D_fixedRD1 = (D_RD1_from_E_PCplus8) ? E_PCplus8 :
                        (D_RD1_from_M_PCplus8) ? M_PCplus8 :
                        (D_RD1_from_M) ? M_fwd_val :
                        (D_RD1_from_W) ? W_fwd_val : D_RD1;
    assign D_fixedRD2 = (D_RD2_from_E_PCplus8) ? E_PCplus8 :
                        (D_RD2_from_M_PCplus8) ? M_PCplus8 :
                        (D_RD2_from_M) ? M_fwd_val :
                        (D_RD2_from_W) ? W_fwd_val : D_RD2;
    assign E_fixedRD1 = (E_RD1_from_M_PCplus8) ? M_PCplus8 :
                        (E_RD1_from_M) ? M_fwd_val :
                        (E_RD1_from_W) ? W_fwd_val : E_RD1;
    assign E_fixedRD2 = (E_RD2_from_M_PCplus8) ? M_PCplus8 :
                        (E_RD2_from_M) ? M_fwd_val :
                        (E_RD2_from_W) ? W_fwd_val : E_RD2;
    assign M_fixedRD2 = (M_RD2_from_W) ? W_fwd_val : M_RD2;

    // tuse and tnew
    assign D_t_rsuse = D_t_rs;
    assign D_t_rtuse = D_t_rt;
    assign D_t_new = D_t;

    assign E_t_rsuse = (E_t_rs == 4'hf) ? 4'hf :
                       (E_t_rs >= 4'h1) ? (E_t_rs - 4'h1) : 4'h0;
    assign E_t_rtuse = (E_t_rt == 4'hf) ? 4'hf :
                       (E_t_rt >= 4'h1) ? (E_t_rt - 4'h1) : 4'h0;
    assign E_t_new = (E_t == 4'hf) ? 4'hf :
                     (E_t >= 4'h1) ? (E_t - 4'h1) : 4'h0;

    assign M_t_rsuse = (M_t_rs == 4'hf) ? 4'hf :
                       (M_t_rs >= 4'h2) ? (M_t_rs - 4'h2) : 4'h0;
    assign M_t_rtuse = (M_t_rt == 4'hf) ? 4'hf :
                       (M_t_rt >= 4'h2) ? (M_t_rt - 4'h2) : 4'h0;
    assign M_t_new = (M_t == 4'hf) ? 4'hf :
                     (M_t >= 4'h2) ? (M_t - 4'h2) : 4'h0;

    assign W_t_rsuse = (W_t_rs == 4'hf) ? 4'hf :
                       (W_t_rs >= 4'h3) ? (W_t_rs - 4'h3) : 4'h0;
    assign W_t_rtuse = (W_t_rt == 4'hf) ? 4'hf :
                       (W_t_rt >= 4'h3) ? (W_t_rt - 4'h3) : 4'h0;
    assign W_t_new = (W_t == 4'hf) ? 4'hf :
                     (W_t >= 4'h3) ? (W_t - 4'h3) : 4'h0;

    // isPCplus8: the link value of jal (type 6'b001010) and jalr (6'b001100)
    // is ready at the end of the E stage, so it is forwarded from E as well
    assign E_isPCplus8 = (E_type == 6'b001010) || (E_type == 6'b001100) || (E_type == 6'b011011) || (E_type == 6'b100001) || (E_type == 6'b100100) || (E_type == 6'b100110) || (E_type == 6'b101010) || (E_type == 6'b101101) || (E_type == 6'b110001) || (E_type == 6'b110100) || (E_type == 6'b110111) || (E_type == 6'b111000);
    assign M_isPCplus8 = (M_type == 6'b001010) || (M_type == 6'b001100) || (M_type == 6'b011011) || (M_type == 6'b100001) || (M_type == 6'b100100) || (M_type == 6'b100110) || (M_type == 6'b101010) || (M_type == 6'b101101) || (M_type == 6'b110001) || (M_type == 6'b110100) || (M_type == 6'b110111) || (M_type == 6'b111000); // 跳转链接类指令bgzall接入isPCplus8，这样后续指令读$31时可以前递
		// 当：1.写入$31寄存器 2.转发PC+8数据 3.PC+8写入在E级已经确定时，为isPCplus8信号添加对应指令Type

    // forward
    // a forward happens when:
    //   1. the source is really PC+8 (jal / jalr) when needed
    //   2. the destination register is not $0
    //   3. producer and consumer name the same register
    //   4. the consumer really reads that operand (t_use != 4'hf)
    //   5. the producer really writes a result (t_new != 4'hf)
    //   6. the result is ready before the consumer needs it (t_use >= t_new)
    assign D_RD1_from_E_PCplus8 = (E_isPCplus8 && E_A3 != 5'b00000 && D_rs == E_A3 && D_t_rsuse != 4'hf && E_t_new != 4'hf && D_t_rsuse >= E_t_new) ? 1'b1 : 1'b0;
    assign D_RD2_from_E_PCplus8 = (E_isPCplus8 && E_A3 != 5'b00000 && D_rt == E_A3 && D_t_rtuse != 4'hf && E_t_new != 4'hf && D_t_rtuse >= E_t_new) ? 1'b1 : 1'b0;
    
    assign D_RD1_from_M_PCplus8 = (M_isPCplus8 && M_fixed_A3 != 5'b00000 && D_rs == M_fixed_A3 && D_t_rsuse != 4'hf && M_t_new != 4'hf && D_t_rsuse >= M_t_new) ? 1'b1 : 1'b0;
    assign D_RD2_from_M_PCplus8 = (M_isPCplus8 && M_fixed_A3 != 5'b00000 && D_rt == M_fixed_A3 && D_t_rtuse != 4'hf && M_t_new != 4'hf && D_t_rtuse >= M_t_new) ? 1'b1 : 1'b0;
    assign E_RD1_from_M_PCplus8 = (M_isPCplus8 && M_fixed_A3 != 5'b00000 && E_rs == M_fixed_A3 && E_t_rsuse != 4'hf && M_t_new != 4'hf && E_t_rsuse >= M_t_new) ? 1'b1 : 1'b0;
    assign E_RD2_from_M_PCplus8 = (M_isPCplus8 && M_fixed_A3 != 5'b00000 && E_rt == M_fixed_A3 && E_t_rtuse != 4'hf && M_t_new != 4'hf && E_t_rtuse >= M_t_new) ? 1'b1 : 1'b0;
    
    assign D_RD1_from_M = (~M_isPCplus8 && M_fixed_A3 != 5'b00000 && D_rs == M_fixed_A3 && D_t_rsuse != 4'hf && M_t_new != 4'hf && D_t_rsuse >= M_t_new) ? 1'b1 : 1'b0;
    assign D_RD2_from_M = (~M_isPCplus8 && M_fixed_A3 != 5'b00000 && D_rt == M_fixed_A3 && D_t_rtuse != 4'hf && M_t_new != 4'hf && D_t_rtuse >= M_t_new) ? 1'b1 : 1'b0;
    assign E_RD1_from_M = (~M_isPCplus8 && M_fixed_A3 != 5'b00000 && E_rs == M_fixed_A3 && E_t_rsuse != 4'hf && M_t_new != 4'hf && E_t_rsuse >= M_t_new) ? 1'b1 : 1'b0;
    assign E_RD2_from_M = (~M_isPCplus8 && M_fixed_A3 != 5'b00000 && E_rt == M_fixed_A3 && E_t_rtuse != 4'hf && M_t_new != 4'hf && E_t_rtuse >= M_t_new) ? 1'b1 : 1'b0;
    
    assign D_RD1_from_W = (W_fwd_en && D_rs == W_A3 && D_t_rsuse != 4'hf && W_t_new != 4'hf && D_t_rsuse >= W_t_new) ? 1'b1 : 1'b0;
    assign D_RD2_from_W = (W_fwd_en && D_rt == W_A3 && D_t_rtuse != 4'hf && W_t_new != 4'hf && D_t_rtuse >= W_t_new) ? 1'b1 : 1'b0;
    assign E_RD1_from_W = (W_fwd_en && E_rs == W_A3 && E_t_rsuse != 4'hf && W_t_new != 4'hf && E_t_rsuse >= W_t_new) ? 1'b1 : 1'b0;
    assign E_RD2_from_W = (W_fwd_en && E_rt == W_A3 && E_t_rtuse != 4'hf && W_t_new != 4'hf && E_t_rtuse >= W_t_new) ? 1'b1 : 1'b0;
    assign M_RD2_from_W = (W_fwd_en && M_rt == W_A3 && M_t_rtuse != 4'hf && W_t_new != 4'hf && M_t_rtuse >= W_t_new) ? 1'b1 : 1'b0;

    // stall /////////////////////////////////
    // pipeline reg
    assign PC_en = (D_stall) ? 1'b0 : 1'b1;
    assign FD_en = (D_stall) ? 1'b0 : 1'b1;
    assign DE_en = 1'b1;
    assign EM_en = 1'b1;
    assign MW_en = 1'b1;

    assign FD_clear = ((D_type == 6'b011011) && (D_zero == 1'b0) && (D_stall == 1'b0)) ? 1'b1 : // BGEZALL
							 ((D_type == 6'b100100) && (D_zero == 1'b0) && (D_stall == 1'b0)) ? 1'b1 : // BONALL
							 ((D_type == 6'b101010) && (D_zero == 1'b0) && (D_stall == 1'b0)) ? 1'b1 : // BSVEALL
							 ((D_type == 6'b101101) && (D_zero == 1'b0) && (D_stall == 1'b0)) ? 1'b1 : // JTL
							 ((D_type == 6'b110001) && (D_zero == 1'b0) && (D_stall == 1'b0)) ? 1'b1 : // CJOC
							 1'b0; 
	// 当相应Type指令经过CMP判断不符合条件需要清空延迟槽、并且无D_stall信号时清空延迟槽
							
    assign DE_clear = (D_stall) ? 1'b1 : 1'b0;
    assign EM_clear = 1'b0;
    assign MW_clear = 1'b0;

    // stall (insert one bubble) when:
    //   1. the destination register is not $0
    //   2. producer and consumer name the same register
    //   3. the consumer really reads that operand (t_use != 4'hf)
    //   4. the producer really writes a result (t_new != 4'hf)
    //   5. the result is NOT ready in time (t_use < t_new)
    assign D_stall = ((E_type == 6'b100010) && (D_t_rsuse != 4'hf || D_t_rtuse != 4'hf)) ? 1'b1 : // lrm的目的寄存器编号要到M级后才算出来，如果紧跟lrm后读取word[4:0]，无法匹配就会漏掉阻塞。
							((E_type == 6'b100101) && (D_t_rsuse != 4'hf || D_t_rtuse != 4'hf)) ? 1'b1 : // lhogez的目的寄存器也是
							((E_type == 6'b101011) && (D_t_rsuse != 4'hf || D_t_rtuse != 4'hf)) ? 1'b1 : // lwrev也是
							((E_type == 6'b101110) && (D_t_rsuse != 4'hf || D_t_rtuse != 4'hf)) ? 1'b1 : // lwoc也是
							((E_type == 6'b110010) && (D_t_rsuse != 4'hf || D_t_rtuse != 4'hf)) ? 1'b1 : // ccs
							((E_type == 6'b110101) && (D_t_rsuse != 4'hf || D_t_rtuse != 4'hf)) ? 1'b1 : // lhp
							((E_type == 6'b111001) && (D_t_rsuse != 4'hf || D_t_rtuse != 4'hf)) ? 1'b1 : // lweo
							(E_A3 != 5'b00000 && D_rs == E_A3 && D_t_rsuse != 4'hf && E_t_new != 4'hf && D_t_rsuse < E_t_new) ? 1'b1 :
                     (E_A3 != 5'b00000 && D_rt == E_A3 && D_t_rtuse != 4'hf && E_t_new != 4'hf && D_t_rtuse < E_t_new) ? 1'b1 :
                     (M_fixed_A3 != 5'b00000 && D_rs == M_fixed_A3 && D_t_rsuse != 4'hf && M_t_new != 4'hf && D_t_rsuse < M_t_new) ? 1'b1 :
                     (M_fixed_A3 != 5'b00000 && D_rt == M_fixed_A3 && D_t_rtuse != 4'hf && M_t_new != 4'hf && D_t_rtuse < M_t_new) ? 1'b1 :
                     (W_A3 != 5'b00000 && D_rs == W_A3 && D_t_rsuse != 4'hf && W_t_new != 4'hf && D_t_rsuse < W_t_new) ? 1'b1 :
                     (W_A3 != 5'b00000 && D_rt == W_A3 && D_t_rtuse != 4'hf && W_t_new != 4'hf && D_t_rtuse < W_t_new) ? 1'b1 : 1'b0;
	// 当寄存器编号在M级后才算出来时可能导致下一条指令读取DM错误漏掉阻塞，因此对于M级后确定寄存器编号指令添加阻塞
    
endmodule

/*
`timescale 1ns / 1ps

module tb_mips;

    reg clk   = 1'b0;
    reg reset = 1'b1;

    integer cycle = 0;
    integer i;

    // 只连接最外层已有的 clk/reset，不增加 mips 端口
    mips dut(
        .clk(clk),
        .reset(reset)
    );

    always #5 clk = ~clk;

    // 可选：把内部信号拉到 TB 层，方便波形查看
    wire [31:0] obs_F_PC    = dut.F_PC;
    wire [31:0] obs_F_Instr = dut.F_Instr;
    wire [31:0] obs_D_PC    = dut.D_PC;
    wire [31:0] obs_D_Instr = dut.D_Instr;
    wire [31:0] obs_E_PC    = dut.E_PC;
    wire [31:0] obs_E_Out   = dut.E_outputA;
    wire [31:0] obs_M_PC    = dut.M_PC;
    wire [31:0] obs_M_addr  = dut.M_addr;
    wire [31:0] obs_W_PC    = dut.W_PC;
    wire [31:0] obs_W_WD    = dut.W_WD_Reg;
    wire        obs_stall   = dut.D_stall;

    initial begin
        $dumpfile("mips.vcd");
        // 0 表示 dump tb_mips 下所有层次，包括 dut 内部
        $dumpvars(0, tb_mips);

        reset = 1'b1;
        repeat (3) @(posedge clk);
        #1 reset = 1'b0;

        repeat (300) @(posedge clk);
        $finish;
    end

    // 在 negedge 打印，避开 posedge 非阻塞赋值竞争
    always @(negedge clk) begin
        if (!reset) begin
            cycle = cycle + 1;
            $display("---- cycle %0d t=%0t ----", cycle, $time);

            $display("F: PC=%h NPC=%h Instr=%h",
                     dut.F_PC, dut.F_NPC, dut.F_Instr);

            $display("D: PC=%h Instr=%h op=%h fn=%h rs=%0d rt=%0d rd=%0d A3=%0d type=%h",
                     dut.D_PC, dut.D_Instr, dut.D_OpCode, dut.D_Funct,
                     dut.D_rs, dut.D_rt, dut.D_rd, dut.D_A3, dut.D_type);

            $display("   RD1=%h RD2=%h fRD1=%h fRD2=%h ext=%h zero=%b NPCsel=%b",
                     dut.D_RD1, dut.D_RD2,
                     dut.D_fixedRD1, dut.D_fixedRD2,
                     dut.D_ext32, dut.D_zero, dut.D_NPC_sel);

            $display("   stall=%b PC_en=%b FD_en=%b FD_clear=%b DE_clear=%b",
                     dut.D_stall, dut.PC_en, dut.FD_en,
                     dut.FD_clear, dut.DE_clear);

            $display("E: PC=%h Instr=%h type=%h A3=%0d inA=%h inB=%h out=%h",
                     dut.E_PC, dut.E_Instr, dut.E_type, dut.E_A3,
                     dut.E_inputA, dut.E_inputB, dut.E_outputA);

            $display("   t_rsuse=%h t_rtuse=%h t_new=%h",
                     dut.E_t_rsuse, dut.E_t_rtuse, dut.E_t_new);

            $display("M: PC=%h Instr=%h type=%h A3=%0d addr=%h WDmem=%h data=%h MemWrite=%b",
                     dut.M_PC, dut.M_Instr, dut.M_type, dut.M_fixed_A3,
                     dut.M_addr, dut.M_WD_Mem, dut.M_data, dut.M_MemWrite);

            $display("W: PC=%h Instr=%h type=%h A3=%0d WD=%h RegWrite=%b MemtoReg=%b PCtoReg=%b",
                     dut.W_PC, dut.W_Instr, dut.W_type, dut.W_A3,
                     dut.W_WD_Reg, dut.W_RegWrite,
                     dut.W_MemtoReg, dut.W_PCtoReg);

            // 如需打印非零寄存器，可取消注释：
            // for (i = 1; i < 32; i = i + 1) begin
            //     if (dut.GRF.regs[i] !== 32'h0)
            //         $display("   $%0d = %h", i, dut.GRF.regs[i]);
            // end
        end
    end

endmodule
*/
