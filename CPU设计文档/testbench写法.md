# testbench写法

### 1. 使用定制MARS编写程序，如

```
addi $t1, $zero, 3
addi $t2, $zero, 4
add $t3, $t1, $t2
sw $t3, 0($t1)
```

使用十六进制编码导出为`code.txt`，并放置在`mips.xise`同目录下

### 2. 添加testbench

```verilog
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: mips_tb
// Description: Testbench for 5-stage pipelined MIPS CPU (ISim compatible).
//   - Keeps top-level mips(clk, reset) port interface unchanged.
//   - Exposes all pipeline stage signals, forwarding/stall control signals,
//     and all 32 GPRs as top-level wires in mips_tb for easy ISim waveform viewing.
//   - Relies on IM module loading external "code.hex" via $readmemh.
//////////////////////////////////////////////////////////////////////////////////

module mips_tb;

    // -------------------------------------------------------------------------
    // 1. 顶层激励信号（保持 mips 端口外观完全不变）
    // -------------------------------------------------------------------------
    reg clk;
    reg reset;

    integer cycle;
    integer i;

    mips uut (
        .clk   (clk),
        .reset (reset)
    );

    // 10ns 时钟周期（上升沿触发，下降沿采样打印）
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // -------------------------------------------------------------------------
    // 2. 外显五级流水线内部信号（在 ISim 中直接添加到 Waveform 即可查看）
    // -------------------------------------------------------------------------
    // [F 级] 取指
    wire [31:0] F_PC          = uut.F_PC;
    wire [31:0] F_NPC         = uut.F_NPC;
    wire [31:0] F_PCplus8     = uut.F_PCplus8;
    wire [31:0] F_Instr       = uut.F_Instr;

    // [D 级] 译码与分支/跳转
    wire [31:0] D_PC          = uut.D_PC;
    wire [31:0] D_Instr       = uut.D_Instr;
    wire [5:0]  D_OpCode      = uut.D_OpCode;
    wire [5:0]  D_Funct       = uut.D_Funct;
    wire [4:0]  D_rs          = uut.D_rs;
    wire [4:0]  D_rt          = uut.D_rt;
    wire [4:0]  D_rd          = uut.D_rd;
    wire [4:0]  D_A3          = uut.D_A3;
    wire [4:0]  D_fixed_A3    = uut.D_fixed_A3;
    wire [2:0]  D_NPC_sel     = uut.D_NPC_sel;
    wire [5:0]  D_type        = uut.D_type;
    wire [31:0] D_RD1         = uut.D_RD1;
    wire [31:0] D_RD2         = uut.D_RD2;
    wire [31:0] D_fixedRD1    = uut.D_fixedRD1;
    wire [31:0] D_fixedRD2    = uut.D_fixedRD2;
    wire [31:0] D_ext32       = uut.D_ext32;
    wire        D_zero        = uut.D_zero;

    // [E 级] 执行
    wire [31:0] E_PC          = uut.E_PC;
    wire [31:0] E_Instr       = uut.E_Instr;
    wire [5:0]  E_type        = uut.E_type;
    wire [4:0]  E_A3          = uut.E_A3;
    wire [31:0] E_fixedRD1    = uut.E_fixedRD1;
    wire [31:0] E_fixedRD2    = uut.E_fixedRD2;
    wire [31:0] E_inputA      = uut.E_inputA;
    wire [31:0] E_inputB      = uut.E_inputB;
    wire [31:0] E_outputA     = uut.E_outputA;
    wire [3:0]  E_t_rsuse     = uut.E_t_rsuse;
    wire [3:0]  E_t_rtuse     = uut.E_t_rtuse;
    wire [3:0]  E_t_new       = uut.E_t_new;

    // [M 级] 访存与自定义结果修正
    wire [31:0] M_PC          = uut.M_PC;
    wire [31:0] M_Instr       = uut.M_Instr;
    wire [5:0]  M_type        = uut.M_type;
    wire [4:0]  M_A3          = uut.M_A3;
    wire [4:0]  M_fixed_A3    = uut.M_fixed_A3;
    wire        M_MemWrite    = uut.M_MemWrite;
    wire [31:0] M_addr        = uut.M_addr;
    wire [31:0] M_WD_Mem      = uut.M_WD_Mem;
    wire [31:0] M_data        = uut.M_data;
    wire [31:0] M_fixed_data  = uut.M_fixed_data;
    wire [31:0] M_RegWriteData= uut.M_RegWriteData;
    wire [31:0] M_fwd_val     = uut.M_fwd_val;

    // [W 级] 写回
    wire [31:0] W_PC          = uut.W_PC;
    wire [31:0] W_Instr       = uut.W_Instr;
    wire [5:0]  W_type        = uut.W_type;
    wire [4:0]  W_A3          = uut.W_A3;
    wire [31:0] W_outputA     = uut.W_outputA;
    wire [31:0] W_data        = uut.W_data;
    wire [31:0] W_WD_Reg      = uut.W_WD_Reg;
    wire        W_RegWrite    = uut.W_RegWrite;
    wire        W_MemtoReg    = uut.W_MemtoReg;
    wire        W_PCtoReg     = uut.W_PCtoReg;

    // [冒险控制] 阻塞 / 清空 / 转发
    wire        D_stall       = uut.D_stall;
    wire        PC_en         = uut.PC_en;
    wire        FD_en         = uut.FD_en;
    wire        FD_clear      = uut.FD_clear;
    wire        DE_clear      = uut.DE_clear;
    wire        E_isPCplus8   = uut.E_isPCplus8;
    wire        M_isPCplus8   = uut.M_isPCplus8;

    wire        D_RD1_from_E8 = uut.D_RD1_from_E_PCplus8;
    wire        D_RD2_from_E8 = uut.D_RD2_from_E_PCplus8;
    wire        D_RD1_from_M8 = uut.D_RD1_from_M_PCplus8;
    wire        D_RD2_from_M8 = uut.D_RD2_from_M_PCplus8;
    wire        D_RD1_from_M  = uut.D_RD1_from_M;
    wire        D_RD2_from_M  = uut.D_RD2_from_M;
    wire        D_RD1_from_W  = uut.D_RD1_from_W;
    wire        D_RD2_from_W  = uut.D_RD2_from_W;
    wire        E_RD1_from_M8 = uut.E_RD1_from_M_PCplus8;
    wire        E_RD2_from_M8 = uut.E_RD2_from_M_PCplus8;
    wire        E_RD1_from_M  = uut.E_RD1_from_M;
    wire        E_RD2_from_M  = uut.E_RD2_from_M;
    wire        E_RD1_from_W  = uut.E_RD1_from_W;
    wire        E_RD2_from_W  = uut.E_RD2_from_W;
    wire        M_RD2_from_W  = uut.M_RD2_from_W;

    // -------------------------------------------------------------------------
    // 3. 外显 32 个通用寄存器值（若 GRF 内部数组名为 rf/R，请同步修改 regs）
    // -------------------------------------------------------------------------
    wire [31:0] reg_00_zero = uut.GRF.regs[0];
    wire [31:0] reg_01_at   = uut.GRF.regs[1];
    wire [31:0] reg_02_v0   = uut.GRF.regs[2];
    wire [31:0] reg_03_v1   = uut.GRF.regs[3];
    wire [31:0] reg_04_a0   = uut.GRF.regs[4];
    wire [31:0] reg_05_a1   = uut.GRF.regs[5];
    wire [31:0] reg_06_a2   = uut.GRF.regs[6];
    wire [31:0] reg_07_a3   = uut.GRF.regs[7];
    wire [31:0] reg_08_t0   = uut.GRF.regs[8];
    wire [31:0] reg_09_t1   = uut.GRF.regs[9];
    wire [31:0] reg_10_t2   = uut.GRF.regs[10];
    wire [31:0] reg_11_t3   = uut.GRF.regs[11];
    wire [31:0] reg_12_t4   = uut.GRF.regs[12];
    wire [31:0] reg_13_t5   = uut.GRF.regs[13];
    wire [31:0] reg_14_t6   = uut.GRF.regs[14];
    wire [31:0] reg_15_t7   = uut.GRF.regs[15];
    wire [31:0] reg_16_s0   = uut.GRF.regs[16];
    wire [31:0] reg_17_s1   = uut.GRF.regs[17];
    wire [31:0] reg_18_s2   = uut.GRF.regs[18];
    wire [31:0] reg_19_s3   = uut.GRF.regs[19];
    wire [31:0] reg_20_s4   = uut.GRF.regs[20];
    wire [31:0] reg_21_s5   = uut.GRF.regs[21];
    wire [31:0] reg_22_s6   = uut.GRF.regs[22];
    wire [31:0] reg_23_s7   = uut.GRF.regs[23];
    wire [31:0] reg_24_t8   = uut.GRF.regs[24];
    wire [31:0] reg_25_t9   = uut.GRF.regs[25];
    wire [31:0] reg_26_k0   = uut.GRF.regs[26];
    wire [31:0] reg_27_k1   = uut.GRF.regs[27];
    wire [31:0] reg_28_gp   = uut.GRF.regs[28];
    wire [31:0] reg_29_sp   = uut.GRF.regs[29];
    wire [31:0] reg_30_fp   = uut.GRF.regs[30];
    wire [31:0] reg_31_ra   = uut.GRF.regs[31];

    // -------------------------------------------------------------------------
    // 4. 复位与仿真运行控制
    // -------------------------------------------------------------------------
    initial begin
        cycle = 0;
        reset = 1'b1;

        // 保持 2 个完整时钟周期的同步复位，之后在下降沿前释放
        repeat (2) @(posedge clk);
        #1 reset = 1'b0;

        // 运行 500 个时钟周期（可根据你的 code.hex 指令长度自行调大或调小）
        repeat (500) @(posedge clk);

        $display("============================================================");
        $display("Simulation finished at cycle %0d (time = %0t ns)", cycle, $time);
        $display("Final Non-Zero Registers:");
        for (i = 1; i < 32; i = i + 1) begin
            if (uut.GRF.regs[i] !== 32'h00000000) begin
                $display("  $%02d = %h", i, uut.GRF.regs[i]);
            end
        end
        $display("============================================================");
        $finish;
    end

    // -------------------------------------------------------------------------
    // 5. 每个时钟下降沿打印当前拍的关键运行信息（辅助配合 ISim 波形定位）
    // -------------------------------------------------------------------------
    always @(negedge clk) begin
        if (!reset) begin
            cycle = cycle + 1;
            $display("---- [Cycle %0d | t=%0t] F_PC=%h F_Instr=%h | D_PC=%h D_type=%b zero=%b | E_PC=%h outA=%h | M_PC=%h fixA3=%0d RegWD=%h | stall=%b FD_clr=%b ----",
                     cycle, $time,
                     F_PC, F_Instr,
                     D_PC, D_type, D_zero,
                     E_PC, E_outputA,
                     M_PC, M_fixed_A3, M_RegWriteData,
                     D_stall, FD_clear);

            // 打印寄存器写回动作（标准北航/课程评测格式）
            if (W_RegWrite && (W_A3 != 5'd0)) begin
                $display("@%h: $%d <= %h", W_PC, W_A3, W_WD_Reg);
            end

            // 打印数据存储器写入动作
            if (M_MemWrite) begin
                $display("@%h: *%h <= %h", M_PC, M_addr, M_WD_Mem);
            end
        end
    end

endmodule
```

### 3. 运行ISim

tb将在运行时将`code.txt`导入CPU的IM.v中，随后查看各信号波形图进行检查