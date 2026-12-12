`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: dm
// Description: 3072 x 32-bit data memory (12KiB, 0x00000000 - 0x00002FFF).
//              Asynchronous read, synchronous write, synchronous reset.
//              Prints every write, as required by the online judge:
//                  <time>@<instr addr>: *<addr> <= <data>
//////////////////////////////////////////////////////////////////////////////////
module DM(
    input  wire        clk,
    input  wire        reset,
    input  wire        WE,
    input  wire [31:0] pc,
    input  wire [31:0] addr,
    input  wire [31:0] WD,
    output wire [31:0] data
    );

reg [31:0] RAM [0:3071];
integer i;

assign data = RAM[addr[13:2]];

always @(posedge clk) begin
    if (reset) begin
        for (i = 0; i < 3072; i = i + 1) begin
            RAM[i] <= 32'd0;
        end
    end else if (WE) begin
        RAM[addr[13:2]] <= WD;
        $display("%0d@%h: *%h <= %h", $time, pc, addr, WD);
    end
end

endmodule
