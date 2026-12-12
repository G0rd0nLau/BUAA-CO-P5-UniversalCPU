`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: pc
// Description: program counter, synchronous reset to 0x00003000.
//////////////////////////////////////////////////////////////////////////////////
module PC(
    input  wire        clk,
    input  wire        reset,
    input  wire        PC_en,
    input  wire [31:0] NPC,
    output reg  [31:0] PC
    );

always @(posedge clk) begin
    if (reset) begin
        PC <= 32'h0000_3000;
    end
    else if (PC_en) begin
        PC <= NPC;
    end
end

endmodule
