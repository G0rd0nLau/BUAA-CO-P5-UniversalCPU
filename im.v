`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: im
// Description: 4096 x 32-bit instruction memory (16KiB, 0x00003000 - 0x00006FFF).
//              The online judge puts the program in code.txt (one hex word per
//              line, first word = the instruction at 0x00003000).
//////////////////////////////////////////////////////////////////////////////////
module IM(
    input  wire [31:0] addr,
    output wire [31:0] data
    );

reg [31:0] rom [0:4095];
integer i;

initial begin
    for (i = 0; i < 4096; i = i + 1) begin
        rom[i] = 32'h00000000;
    end
    $readmemh("code.txt", rom);
end

// 16KiB window based at 0x00003000
assign data = rom[(addr - 32'h00003000) >> 2];

endmodule
