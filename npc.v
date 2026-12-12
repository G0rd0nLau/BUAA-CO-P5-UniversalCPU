`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: npc
// Description: next PC selection.
//   jump  : j / jal
//   jr    : jr / jalr (target is rs)
//   branch: beq (zero) or bne (!zero), resolved in the D stage
//////////////////////////////////////////////////////////////////////////////////
module NPC (
    input  wire [31:0] F_PC,
    input  wire [15:0] imm16,
    input  wire [25:0] imm26,
    input  wire [31:0] GRF,
    input  wire [2:0]  NPC_sel,
    input  wire        zero,
	 input  wire [31:0] BLTZALX_RD2,
	 input  wire [31:0] jtl_relative,
	 input  wire [31:0] jtl_register_sum,
    output wire [31:0] npc
    );

parameter PCPLUS4  = 3'b000,
          IMM26    = 3'b001,
          GRFconst = 3'b010,
          IMM16    = 3'b011,
			 DISP 	 = 3'b100, // bltzalx
			 JTL		 = 3'b101; // jtl

wire [31:0] sign_ext;
wire [31:0] NPC_PCplus4;
wire [31:0] NPC_imm16;
wire [31:0] NPC_imm26;
wire [31:0] NPC_GRF;
wire [31:0] DISP_TEMP;
wire [31:0] NPC_DISP; // bltzalx

assign sign_ext = {{14{imm16[15]}}, imm16, 2'b00}; // sign extend, then x4
assign NPC_PCplus4 = F_PC + 32'h00000004;
assign NPC_imm16 = F_PC + sign_ext;               // delay slot: the branch sits in D, so F_PC is already branch_PC+4
assign NPC_imm26 = {F_PC[31:28], imm26, 2'b00};   // the upper 4 bits come from PC+4
assign NPC_GRF = GRF;
assign DISP_TEMP = ({{16{imm16[15]}}, imm16} + (32'd1 << BLTZALX_RD2[1:0])) << 2;
assign NPC_DISP = F_PC + DISP_TEMP; // bltzalx pc+4+displacement

assign npc = (NPC_sel == PCPLUS4)  ? NPC_PCplus4 :
             (NPC_sel == IMM26)    ? NPC_imm26   :
             (NPC_sel == GRFconst) ? NPC_GRF     :
             (NPC_sel == IMM16 && zero) ? NPC_imm16 :
				 (NPC_sel == DISP && zero) ? NPC_DISP : // bltzalx
				 (NPC_sel == JTL && zero) ? jtl_relative : // jtl
				 (NPC_sel == JTL && ~zero) ? jtl_register_sum : // jtl
             NPC_PCplus4;

endmodule
