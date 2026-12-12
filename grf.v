`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: grf
// Description: 32 x 32-bit general purpose register file (synchronous reset).
//              Prints every write, as required by the online judge:
//                  <time>@<instr addr>: $<reg> <= <data>
//              $0 is never written.
//////////////////////////////////////////////////////////////////////////////////
module GRF(
    input  wire        clk,
    input  wire        reset,
    input  wire        WE,
    input  wire [31:0] WPC,
    input  wire [4:0]  A1,
    input  wire [4:0]  A2,
    input  wire [4:0]  A3,
    input  wire [31:0] WD,
    output wire [31:0] RD1,
    output wire [31:0] RD2
    );

reg [31:0] regs [0:31];
integer i;

assign RD1 = regs[A1];
assign RD2 = regs[A2];

always @(posedge clk) begin
    if (reset) begin
        for (i = 0; i < 32; i = i + 1) begin
            regs[i] <= 32'd0;
        end
    end else if (WE && (A3 != 5'd0)) begin
        regs[A3] <= WD;
        $display("%0d@%h: $%0d <= %h", $time, WPC, A3, WD);
    end
end

endmodule
