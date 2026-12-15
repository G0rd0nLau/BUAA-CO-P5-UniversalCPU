`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: controller
// Description: main control decoder (MIPS-C integer subset used by the lab).
//   R-type: add 20, addu 21, sub 22, subu 23, and 24, or 25, xor 26, nor 27,
//           slt 2A, sltu 2B, sll 00, srl 02, sra 03, sllv 04, srlv 06,
//           srav 07, jr 08, jalr 09
//   I-type: addi 08, addiu 09, andi 0C, ori 0D, xori 0E, lui 0F, lw 23,
//           sw 2B, beq 04, bne 05
//   J-type: j 02, jal 03
//   add/addi and sub/subu share one datapath: the lab rules say addition and
//   subtraction are unsigned and never trap, so no overflow exception exists.
//   RegDst : 0 = rt, 1 = rd;  RegRa overrides A3 with $31
//   MemtoReg: 0 = ALU, 1 = DM; PCtoReg overrides WD with PC+8 (link)
//   t_rs / t_rt : cycles from the D stage until that source is really read
//   t           : cycles from the D stage until the result can be forwarded
//////////////////////////////////////////////////////////////////////////////////
module Controller(
    input  [5:0]  OpCode,
    input  [5:0]  Funct,
    output reg [2:0]  NPC_sel,
    output reg        RegWrite,
    output reg        EXTop,
    output reg [1:0]  ALUsrc,
    output reg        RegDst,
    output reg        MemWrite,
    output reg        MemtoReg,
    output reg        PCtoReg,
    output reg        RegRa,
    output reg [5:0]  Type,
    output reg [3:0]  t_rs,
    output reg [3:0]  t_rt,
    output reg [3:0]  t
    );

// operation codes, shared with alu.v and cmp.v
parameter ADDU  = 6'b000000,
          SUBU  = 6'b000001,
          ADDIU = 6'b000010,
          XORI  = 6'b000011,
          LUI   = 6'b000100,
          LW    = 6'b000101,
          SW    = 6'b000110,
          BEQ   = 6'b000111,
          BNE   = 6'b001000,
          J     = 6'b001001,
          JAL   = 6'b001010,   // isPCplus8 is hard-wired to this code
          JR    = 6'b001011,
          JALR  = 6'b001100,   // ... and to this one
          ORI   = 6'b001101,
          ANDO  = 6'b001110,
          ORO   = 6'b001111,
          XORO  = 6'b010000,
          NORO  = 6'b010001,
          ANDI  = 6'b010010,
          SLL   = 6'b010011,
          SRL   = 6'b010100,
          SRA   = 6'b010101,
          SLLV  = 6'b010110,
          SRLV  = 6'b010111,
          SRAV  = 6'b011000,
          SLT   = 6'b011001,
          SLTU  = 6'b011010,
			 BGEZALL = 6'b011011,
			 CCO		= 6'b011100, // Q01
			 LWSO		= 6'b011101,
			 CMCO		= 6'b011110,
			 // DEFINE = 6'b100000,
			 
			 BLEZALC = 6'b100001,
			 LRM		= 6'b100010,
			 SWC		= 6'b100011,
			 BONALL 	= 6'b100100,
			 LHOGEZ 	= 6'b100101,
			 BLTZALX = 6'b100110,
			 ADDEI 	= 6'b100111,
			 LBGET	= 6'b101000,
			 FZ		= 6'b101001,
			 BSVEALL = 6'b101010,
			 LWREV 	= 6'b101011,
			 XE 		= 6'b101100,
			 JTL		= 6'b101101,
			 LWOC		= 6'b101110,
			 ADDOI	= 6'b101111,
			 CCC		= 6'b110000,
			 CJOC		= 6'b110001,
			 CCS		= 6'b110010,
			 DSC		= 6'b110011,
			 BLOC		= 6'b110100,
			 LHP		= 6'b110101,
			 TADDU	= 6'b110110,
			 BLEZALS = 6'b110111,
			 BOVC		= 6'b111000,
			 LWEO		= 6'b111001,
			 
          NOP   = 6'b111111;
			 
// ------- 修改Controller会同步到各级 -------

always @(*) begin
    // default: a nop reads nothing and writes nothing
    NPC_sel  = 3'b000;
    RegWrite = 1'b0;
    EXTop    = 1'b0;
    ALUsrc   = 2'b00;
    RegDst   = 1'b0;
    MemWrite = 1'b0;
    MemtoReg = 1'b0;
    PCtoReg  = 1'b0;
    RegRa    = 1'b0;
    Type     = NOP;
    t_rs     = 4'hf;
    t_rt     = 4'hf;
    t        = 4'hf;

    case (OpCode)
    // ------------------------------ R type ------------------------------
    6'b000000: begin
        RegDst = 1'b1;
        case (Funct)
        6'b100000: begin Type = ADDU; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // add
        6'b100001: begin Type = ADDU; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // addu
        6'b100010: begin Type = SUBU; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // sub
        6'b100011: begin Type = SUBU; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // subu
        6'b100100: begin Type = ANDO; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // and
        6'b100101: begin Type = ORO;  RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // or
        6'b100110: begin Type = XORO; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // xor
        6'b100111: begin Type = NORO; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // nor
        6'b101010: begin Type = SLT;  RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // slt
        6'b101011: begin Type = SLTU; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // sltu
        6'b000000: begin Type = SLL;  RegWrite = 1'b1; t_rs = 4'hf; t_rt = 4'h1; t = 4'h2; end // sll
        6'b000010: begin Type = SRL;  RegWrite = 1'b1; t_rs = 4'hf; t_rt = 4'h1; t = 4'h2; end // srl
        6'b000011: begin Type = SRA;  RegWrite = 1'b1; t_rs = 4'hf; t_rt = 4'h1; t = 4'h2; end // sra
        6'b000100: begin Type = SLLV; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // sllv
        6'b000110: begin Type = SRLV; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // srlv
        6'b000111: begin Type = SRAV; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // srav
        6'b001000: begin Type = JR;   NPC_sel = 3'b010; t_rs = 4'h0; end                            // jr
        6'b001001: begin Type = JALR; NPC_sel = 3'b010; RegWrite = 1'b1; PCtoReg = 1'b1;
                          t_rs = 4'h0; t = 4'h0; end                                                // jalr
        // -------------------------- DEFINE Type -------------------------------------------------------------------------
		  6'b110000: begin Type = CCO; RegWrite = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end 						// CCO
		  6'b110001: begin Type = CMCO;RegWrite = 1'b1; RegDst = 1'b1; t_rs = 4'h1; t_rt = 4'hf; t = 4'h2; end 	// CMCO
		  6'b110010: begin Type = SWC; RegWrite = 1'b1; RegDst = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end 	// SWC
		  6'b110011: begin Type = FZ;  RegWrite = 1'b1; RegDst = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end 	// FZ
		  6'b110100: begin Type = XE;  RegWrite = 1'b1; RegDst = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end 		// XE
		  6'b110101: begin Type = CCC; RegWrite = 1'b1; RegDst = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end 	// CCC
		  6'b110110: begin Type = TADDU; RegWrite = 1'b1; RegDst = 1'b1; t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end // taddu
		  default: ;
        endcase
    end
    // ------------------------------ I type ------------------------------
    6'b001000: begin Type = ADDIU; RegWrite = 1'b1; EXTop = 1'b1; ALUsrc = 2'b01; t_rs = 4'h1; t = 4'h2; end // addi
    6'b001001: begin Type = ADDIU; RegWrite = 1'b1; EXTop = 1'b1; ALUsrc = 2'b01; t_rs = 4'h1; t = 4'h2; end // addiu
    6'b001100: begin Type = ANDI;  RegWrite = 1'b1; ALUsrc = 2'b01; t_rs = 4'h1; t = 4'h2; end               // andi
    6'b001101: begin Type = ORI;   RegWrite = 1'b1; ALUsrc = 2'b01; t_rs = 4'h1; t = 4'h2; end               // ori
    6'b001110: begin Type = XORI;  RegWrite = 1'b1; ALUsrc = 2'b01; t_rs = 4'h1; t = 4'h2; end               // xori
    6'b001111: begin Type = LUI;   RegWrite = 1'b1; ALUsrc = 2'b01; t_rs = 4'hf; t = 4'h2; end               // lui
    6'b100011: begin Type = LW;    RegWrite = 1'b1; EXTop = 1'b1; ALUsrc = 2'b01; MemtoReg = 1'b1;
                          t_rs = 4'h1; t = 4'h3; end                                                        // lw
    6'b101011: begin Type = SW;    EXTop = 1'b1; ALUsrc = 2'b01; MemWrite = 1'b1;
                          t_rs = 4'h1; t_rt = 4'h2; end                                                     // sw
    6'b000100: begin Type = BEQ;   NPC_sel = 3'b011; t_rs = 4'h0; t_rt = 4'h0; end                          // beq
    6'b000101: begin Type = BNE;   NPC_sel = 3'b011; t_rs = 4'h0; t_rt = 4'h0; end                          // bne
    // ------------------------------ J type ------------------------------
    6'b000010: begin Type = J;     NPC_sel = 3'b001; end                                                    // j
    6'b000011: begin Type = JAL;   NPC_sel = 3'b001; RegWrite = 1'b1; RegRa = 1'b1; PCtoReg = 1'b1;
                          t = 4'h0; end                                                                     // jal
    // ------------------------------ DEFINE Type -------------------------------------------------------------------------
	 6'b110000: begin Type = BGEZALL; NPC_sel = 3'b011; RegWrite = 1'b1; 
							RegRa = 1'b1; PCtoReg = 1'b1; t_rs = 4'h0; t_rt = 4'hf; t = 4'h0; end 						// BGEZALL
	 //6'b110010: begin Type = BLEZALC; RegWrite = 1'b1; NPC_sel = 3'b011; 
    //						RegRa = 1'b1; PCtoReg = 1'b1; t_rs = 4'h0; t = 4'h0; end 										// BLEZALC
	 6'b110001: begin Type = LWSO; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1; MemtoReg = 1'b1;
							RegRa = 1'b1; t_rs = 4'h1; t_rt = 4'h2; t = 4'h3; end 											// LWSO
	 //6'b110011: begin Type = LRM; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1;
	//						t_rs = 4'h1; t_rt = 4'h2; t = 4'h3; end 																// LRM
							
	 6'b110100: begin Type = BONALL; RegWrite = 1'b1; NPC_sel = 3'b011; EXTop = 1'b1;
							RegRa = 1'b1; PCtoReg = 1'b1;	t_rs = 4'h0; t_rt = 4'h0; t = 4'h0; end 						// BONALL
	 6'b110101: begin Type = LHOGEZ; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1; MemtoReg = 1'b1;
							t_rs = 4'h1; t_rt = 4'hf; t = 4'h3; end 																// LHOGEZ
	 6'b110110: begin Type = BLTZALX; RegWrite = 1'b1; NPC_sel = 3'b100; RegRa = 1'b1; PCtoReg = 1'b1;
							t_rs = 4'h0; t_rt = 4'h0; t = 4'h2; end 																// BLTZALX
	 6'b110111: begin Type = ADDEI; RegWrite = 1'b1; ALUsrc = 2'b01; 
							t_rs = 4'h1; t_rt = 4'h1; t = 4'h2; end 																// ADDEI
	 6'b111000: begin Type = LBGET; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1;
							t_rs = 4'h2; t_rt = 4'hf; t = 4'h3; end 																// LBGET
	 6'b111001: begin Type = BSVEALL; RegWrite = 1'b1; NPC_sel = 3'b011; RegRa = 1'b1; PCtoReg = 1'b1; 
							t_rs = 4'h0; t_rt = 4'h0; t = 4'h1; end 																// BSVEALL
	 6'b111010: begin Type = LWREV; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1;
							t_rs = 4'h1; t_rt = 4'hf; t = 4'h3; end 																// LWREV
	 6'b111011: begin Type = JTL; RegWrite = 1'b1; RegRa = 1'b1; PCtoReg = 1'b1; NPC_sel = 3'b101;
							t_rs = 4'h0; t_rt = 4'h0; t = 4'h0; end 																// JTL
	 6'b111100: begin Type = LWOC; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1;
							t_rs = 4'h1; t_rt = 4'hf; t = 4'h2; end																// LWOC
	 6'b111101: begin Type = ADDOI; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1;
							t_rs = 4'h1; t_rt = 4'hf; t = 4'h2; end																// ADDOI
	 6'b111110: begin Type = CJOC; RegWrite = 1'b1; NPC_sel = 3'b011; PCtoReg = 1'b1; 
							t_rs = 4'h0; t_rt = 4'hf; t = 4'h1; end																// CJOC
	 6'b111111: begin Type = CCS; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1;
							t_rs = 4'h1; t_rt = 4'h2; t = 4'h2; end																// CCS
	 6'b010000: begin Type = DSC; RegWrite = 1'b1; 
							t_rs = 4'hf; t_rt = 4'h1; t = 4'h2; end																// DSC
	 6'b010001: begin Type = BLOC; RegWrite = 1'b1; RegRa = 1'b1; PCtoReg = 1'b1; NPC_sel = 3'b011;
							t_rs = 4'h0; t_rt = 4'h0; t = 4'h1; end																// BLOC
	 6'b010010: begin Type = LHP;  RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1;
							t_rs = 4'h1; t_rt = 4'h2; t = 4'h3; end																// LHP
	 6'b010011: begin Type = BLEZALS; RegWrite = 1'b1; RegRa = 1'b1; PCtoReg = 1'b1; NPC_sel = 3'b011;
							t_rs = 4'h0; t_rt = 4'hf; t = 4'h0; end																// BLEZALS
	 6'b010101: begin Type = BOVC; RegWrite = 1'b1; RegRa = 1'b1; PCtoReg = 1'b1; NPC_sel = 3'b011;
							t_rs = 4'h0; t_rt = 4'h0; t = 4'h1; end																// BOVC
	 6'b010110: begin Type = LWEO; RegWrite = 1'b1; ALUsrc = 2'b01; EXTop = 1'b1; MemtoReg = 1'b1;
							t_rs = 4'h1; t_rt = 4'hf; t = 4'h2; end																// LWEO
	 default: ;
    endcase
end

endmodule
