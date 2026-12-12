# mips 顶层各信号

`mips.v` 把 F/D/E/M/W 五级流水线的组合逻辑、流水寄存器、前递与停顿逻辑连在一起。下面按流水级和功能分组说明。注意：各级都例化了 `Controller`，所以 `D_* / E_* / M_* / W_*` 中同名的控制信号含义相同，只是作用于对应流水级。

---

## 一、F 级：取指

### F_PC[31:0]

当前取指 PC，由 `PC` 模块输出。

- 复位值：`32'h0000_3000`
- 正常更新：`F_PC <= F_NPC`

### F_NPC[31:0]

下一 PC，由 `NPC` 模块产生。

### F_PCplus8[31:0]

```verilog
assign F_PCplus8 = F_PC + 32'h00000008;
```

当前 F 级指令的 `PC+8`，用于 `jal/jalr/bgezall` 等链接指令写 `$31`。

### F_Instr[31:0]

IM 根据 `F_PC` 读出的指令。

### PC_en

PC 更新使能。

- `1`：`PC` 在时钟沿装入 `F_NPC`
- `0`：PC 冻结，保持当前值

当前由：

```verilog
assign PC_en = (D_stall) ? 1'b0 : 1'b1;
```

决定。D 级停顿期间冻结 PC，防止重复取指。

### FD_en

F→D 流水寄存器使能。

- `1`：`FDreg` 在时钟沿把 `F_Instr/F_PCplus8/F_PC` 打入 D 级
- `0`：D 级保持原值

当前：

```verilog
assign FD_en = (D_stall) ? 1'b0 : 1'b1;
```

### FD_clear

F→D 流水寄存器清空。

- `1`：`FDreg` 清零，D 级变为 NOP
- `0`：不清空

当前代码中：

```verilog
assign FD_clear = 1'b0;
```

即正常不清空延迟槽。若要支持“清空延迟槽”的自定义指令，需要把它改为由 D 级控制信号驱动。

---

## 二、D 级：译码、读寄存器、分支比较

### D_PC[31:0]

D 级指令的 PC。

### D_PCplus8[31:0]

D 级指令的 `PC+8`，经流水传到 E/M/W，最终用于链接写回。

### D_Instr[31:0]

D 级指令。

### D_OpCode[5:0]

`D_Instr[31:26]`，主 opcode。

### D_rs[4:0] / D_rt[4:0] / D_rd[4:0]

`D_Instr[25:21] / [20:16] / [15:11]`。

### D_shamt[4:0]

`D_Instr[10:6]`，移位量。

### D_Funct[5:0]

`D_Instr[5:0]`，R 型 funct。

### D_imm16[15:0]

`D_Instr[15:0]`，I 型立即数。

### D_imm26[25:0]

`D_Instr[25:0]`，J 型目标字段。

### D_A1[4:0] / D_A2[4:0]

GRF 读端口地址。

```verilog
assign D_A1 = D_rs;
assign D_A2 = D_rt;
```

### D_A3[4:0]

GRF 写端口地址，在 D 级先算好，随流水传给 E/M/W。

```verilog
assign D_A3 = (D_RegRa) ? 5'b11111 :
              (D_RegDst) ? D_rd : D_rt;
```

取值含义：

- `D_RegRa=1`：强制写 `$31`，优先级最高，用于 `jal`、`bgezall`
- 否则 `D_RegDst=1`：写 `rd`，用于 R 型
- 否则 `D_RegDst=0`：写 `rt`，用于 I 型

### D_RD1[31:0] / D_RD2[31:0]

GRF 原始读出数据。

- `D_RD1 = regs[D_A1]`
- `D_RD2 = regs[D_A2]`

### D_ext32[31:0]

`EXT` 扩展后的 32 位立即数。

由 `D_EXTop` 决定：

- `D_EXTop=1`：符号扩展，用于 `addi/addiu/lw/sw`
- `D_EXTop=0`：零扩展，用于 `andi/ori/xori/lui`

### D_zero

`CMP` 输出，表示条件分支是否成立。

当前 `CMP` 中：

- `BEQ`：`D_fixedRD1 == D_fixedRD2` 时 `D_zero=1`
- `BNE`：`D_fixedRD1 != D_fixedRD2` 时 `D_zero=1`
- 其他类型：`D_zero=0`

`NPC` 中只有：

```verilog
(NPC_sel == IMM16 && zero)
```

才取条件分支目标。

### D_NPC_sel[2:0]

D 级 Controller 产生的下一 PC 选择。

- `000`：`PC+4`，顺序执行
- `001`：J 型目标 `{F_PC[31:28], imm26, 2'b00}`
- `010`：寄存器跳转目标，来自 `D_fixedRD1`，用于 `jr/jalr`
- `011`：条件分支目标，`F_PC + sign_ext(imm16<<2)`，仅当 `D_zero=1` 时取目标

### D_RegDst / D_RegWrite / D_EXTop / D_ALUsrc / D_MemWrite / D_MemtoReg / D_PCtoReg / D_RegRa

D 级 Controller 输出，含义与 `Controller各信号.md` 一致。  
但注意：D 级真正直接使用的主要是：

- `D_NPC_sel`
- `D_RegDst`：用于算 `D_A3`
- `D_EXTop`：用于 `EXT`
- `D_RegRa`：用于算 `D_A3`
- `D_Type`：给 `CMP`
- `D_t_rs/D_t_rt/D_t`：给停顿和前递逻辑

其他控制信号虽然由 DController 产生，但实际写回控制会由 W 级重新译码得到，例如 `W_RegWrite/W_MemtoReg/W_PCtoReg`。

### D_type[5:0]

D 级内部操作码，给 `CMP` 判断 `beq/bne` 等。

### D_t_rs / D_t_rt / D_t

D 级 Controller 给出的“从 D 级起还要过几个周期使用/产生结果”。

当前：

```verilog
assign D_t_rsuse = D_t_rs;
assign D_t_rtuse = D_t_rt;
assign D_t_new   = D_t;
```

取值含义：

- `4'hf`：不使用该源 / 不产生写回结果
- `4'h0`：D 级使用
- `4'h1`：E 级使用
- `4'h2`：M 级使用
- `4'h3`：结果更晚可用，如 `lw`

### DE_en

D→E 流水寄存器使能。

当前恒为 `1`：

```verilog
assign DE_en = 1'b1;
```

### DE_clear

D→E 流水寄存器清空。

当前：

```verilog
assign DE_clear = (D_stall) ? 1'b1 : 1'b0;
```

取值含义：

- `1`：D 级停顿，E 级插入气泡，防止错误指令继续执行
- `0`：正常把 D 级结果锁存进 E 级

---

## 三、E 级：执行

### E_PC[31:0]

E 级指令 PC。

### E_PCplus8[31:0]

E 级指令 `PC+8`。

### E_Instr[31:0]

E 级指令。

### E_OpCode / E_rs / E_rt / E_rd / E_shamt / E_Funct / E_imm16 / E_imm26

从 `E_Instr` 重新拆出的字段，供 E 级 Controller、ALU 和转发逻辑使用。

### E_RD1[31:0] / E_RD2[31:0]

DE 寄存器锁存下来的源操作数。  
注意：DEreg 锁存的是 D 级修正后的：

```verilog
.D_RD1(D_fixedRD1),
.D_RD2(D_fixedRD2)
```

即已经过 D 级前递修正的值。

### E_A3[4:0]

E 级目标寄存器号。

### E_ext32[31:0]

扩展立即数，随流水进入 E 级。

### E_ALUsrc

E 级 ALU B 端口选择。

```verilog
assign E_inputB = (E_ALUsrc) ? E_ext32 : E_fixedRD2;
```

- `1`：使用扩展立即数 `E_ext32`
- `0`：使用寄存器值 `E_fixedRD2`

### E_type[5:0]

E 级内部操作码，给 ALU 使用。

### E_t_rs / E_t_rt / E_t

E 级重新译码得到的时序参数。

在 E 级转换为：

```verilog
E_t_rsuse = (E_t_rs == 4'hf) ? 4'hf :
            (E_t_rs >= 4'h1) ? (E_t_rs - 4'h1) : 4'h0;
E_t_rtuse = ... 同上;
E_t_new   = (E_t == 4'hf) ? 4'hf :
            (E_t >= 4'h1) ? (E_t - 4'h1) : 4'h0;
```

含义：从 E 级当前时刻起，还需要几个周期使用/产生结果。减 1 是因为已经从 D 级推进到 E 级。

### E_inputA[31:0]

ALU A 操作数：

```verilog
assign E_inputA = E_fixedRD1;
```

即经过 E 级前递修正后的 `rs`。

### E_inputB[31:0]

ALU B 操作数：

```verilog
assign E_inputB = (E_ALUsrc) ? E_ext32 : E_fixedRD2;
```

### E_outputA[31:0]

ALU 输出结果。

### EM_en

E→M 流水寄存器使能。

当前：

```verilog
assign EM_en = 1'b1;
```

### EM_clear

E→M 流水寄存器清空。

当前：

```verilog
assign EM_clear = 1'b0;
```

即当前设计不会在 E 级清空 M 级。若自定义控制指令在 E 级解析并要求清空延迟槽，需要修改它。

---

## 四、M 级：访存

### M_PC[31:0]

M 级指令 PC，也用于 DM 写日志打印。

### M_PCplus8[31:0]

M 级指令 `PC+8`。

### M_Instr[31:0]

M 级指令。

### M_OpCode / M_rs / M_rt / M_rd / M_shamt / M_Funct / M_imm16 / M_imm26

从 `M_Instr` 重新拆出的字段。

### M_A3[4:0]

M 级目标寄存器号。

### M_outputA[31:0]

M 级 ALU 结果，通常作为访存地址。

```verilog
assign M_addr = M_outputA;
```

### M_RD2[31:0]

M 级源操作数 2，经 EMreg 锁存。EMreg 锁存的是：

```verilog
.E_RD2(E_fixedRD2)
```

即 E 级修正后的 `rt`。

### M_addr[31:0]

DM 地址：

```verilog
assign M_addr = M_outputA;
```

### M_WD_Mem[31:0]

DM 写数据：

```verilog
assign M_WD_Mem = M_fixedRD2;
```

`M_fixedRD2` 会接受 W 级前递，用于 `sw` 的存储数据相关。

### M_data[31:0]

DM 读出数据，异步读：

```verilog
assign data = RAM[addr[13:2]];
```

### M_MemWrite

M 级写存储器使能。

- `1`：DM 在时钟沿写入
- `0`：不写

只有 `sw` 置 1。

### M_type[5:0]

M 级内部操作码。

### M_t_rs / M_t_rt / M_t

M 级重新译码得到的时序参数，转换为：

```verilog
M_t_rsuse = (M_t_rs == 4'hf) ? 4'hf :
            (M_t_rs >= 4'h2) ? (M_t_rs - 4'h2) : 4'h0;
M_t_rtuse = ...;
M_t_new   = (M_t == 4'hf) ? 4'hf :
            (M_t >= 4'h2) ? (M_t - 4'h2) : 4'h0;
```

减 2 表示从 D 级推进到 M 级已经过了 2 个周期。

### MW_en

M→W 流水寄存器使能。

当前：

```verilog
assign MW_en = 1'b1;
```

### MW_clear

M→W 流水寄存器清空。

当前：

```verilog
assign MW_clear = 1'b0;
```

即当前设计不会在 M 级清空 W 级。

---

## 五、W 级：写回

### W_PC[31:0]

W 级指令 PC，作为 GRF 写日志中的指令地址。

### W_PCplus8[31:0]

W 级指令 `PC+8`，用于链接写回。

### W_Instr[31:0]

W 级指令。

### W_A3[4:0]

W 级写寄存器号。

### W_outputA[31:0]

W 级 ALU 结果。

### W_data[31:0]

W 级 DM 读出数据。

### W_WD_Reg[31:0]

GRF 写回数据选择：

```verilog
assign W_WD_Reg = (W_PCtoReg) ? W_PCplus8 :
                  (W_MemtoReg) ? W_data : W_outputA;
```

取值含义：

- `W_PCtoReg=1`：写 `W_PCplus8`，用于 `jal/jalr/bgezall`
- 否则 `W_MemtoReg=1`：写 DM 数据 `W_data`，用于 `lw`
- 否则：写 ALU 结果 `W_outputA`

### W_RegWrite

W 级寄存器写使能。

- `1`：GRF 在时钟沿写 `W_A3`
- `0`：不写

GRF 内部还会检查：

```verilog
if (WE && (A3 != 5'd0))
```

所以 `$0` 永远不会被写。

### W_MemtoReg / W_PCtoReg

W 级 Controller 重新译码得到，用于 `W_WD_Reg` 选择。

### W_type / W_t_rs / W_t_rt / W_t

W 级重新译码得到的内部操作码和时序参数，转换为：

```verilog
W_t_rsuse = (W_t_rs == 4'hf) ? 4'hf :
            (W_t_rs >= 4'h3) ? (W_t_rs - 4'h3) : 4'h0;
W_t_rtuse = ...;
W_t_new   = (W_t == 4'hf) ? 4'hf :
            (W_t >= 4'h3) ? (W_t - 4'h3) : 4'h0;
```

减 3 表示从 D 级推进到 W 级已经过了 3 个周期。

---

## 六、前递信号

### D_fixedRD1 / D_fixedRD2

D 级修正后的源操作数，供：

- `CMP` 比较
- `DEreg` 锁存进 E 级
- `NPC` 的寄存器跳转目标 `jr/jalr`

优先级：

```verilog
D_fixedRD1 = E_PCplus8 > M_PCplus8 > M_outputA > W_WD_Reg > D_RD1
```

即 `E > M > W`。

### E_fixedRD1 / E_fixedRD2

E 级修正后的 ALU 操作数。

优先级：

```verilog
E_fixedRD1 = M_PCplus8 > M_outputA > W_WD_Reg > E_RD1
```

### M_fixedRD2

M 级修正后的存储数据，用于 `sw`：

```verilog
assign M_WD_Mem = M_fixedRD2;
```

优先级：

```verilog
M_fixedRD2 = W_WD_Reg ? W_WD_Reg : M_RD2
```

### D_RD1_from_E_PCplus8 / D_RD2_from_E_PCplus8

D 级从 E 级前递链接值 `E_PCplus8`。

- `1`：D 级该源寄存器匹配 E 级 `A3`，且 E 级是链接指令，且时序满足 `D_t_use >= E_t_new`
- `0`：不前递

### D_RD1_from_M_PCplus8 / D_RD2_from_M_PCplus8  
### E_RD1_from_M_PCplus8 / E_RD2_from_M_PCplus8

从 M 级前递链接值 `M_PCplus8`。

### D_RD1_from_M / D_RD2_from_M  
### E_RD1_from_M / E_RD2_from_M

从 M 级前递普通 ALU 结果 `M_outputA`。

### D_RD1_from_W / D_RD2_from_W  
### E_RD1_from_W / E_RD2_from_W  
### M_RD2_from_W

从 W 级前递写回值 `W_WD_Reg`。

这些前递信号都是 1 位：

- `1`：启用对应前递路径
- `0`：不启用

启用条件统一为：

1. 目标寄存器不是 `$0`
2. 生产者和消费者寄存器号相同
3. 消费者确实读取该源，即 `t_use != 4'hf`
4. 生产者确实产生结果，即 `t_new != 4'hf`
5. 结果已就绪，即 `t_use >= t_new`

### E_isPCplus8 / M_isPCplus8

表示 E/M 级当前指令是否是链接指令，链接值需要从 `PCplus8` 前递。

当前代码：

```verilog
assign E_isPCplus8 = (E_type == 6'b001010) || (E_type == 6'b001100);
assign M_isPCplus8 = (M_type == 6'b001010) || (M_type == 6'b001100);
```

即：

- `6'b001010`：`JAL`
- `6'b001100`：`JALR`

如果新增 `bgezall`，应把它的 `Type` 也加进来。

---

## 七、停顿信号

### D_stall

D 级检测到的数据相关停顿。

- `1`：需要插入气泡，冻结 PC 和 FD，清空 DE
- `0`：正常流动

停顿条件：

```verilog
t_use < t_new
```

并且要求：

1. 目标寄存器不是 `$0`
2. 生产者与消费者寄存器号相同
3. 消费者确实读取该源
4. 生产者确实产生结果

D_stall 会检查 E/M/W 三级中可能的生产者。若 E/M/W 中任一匹配且结果来不及前递，则停顿。

### PC_en / FD_en / DE_en / EM_en / MW_en

取值：

- `PC_en=0`：D_stall 时冻结 PC
- `FD_en=0`：D_stall 时冻结 F→D
- `DE_en=1`：DE 始终使能
- `EM_en=1`：EM 始终使能
- `MW_en=1`：MW 始终使能

### FD_clear / DE_clear / EM_clear / MW_clear

当前：

```verilog
assign FD_clear = 1'b0;
assign DE_clear = (D_stall) ? 1'b1 : 1'b0;
assign EM_clear = 1'b0;
assign MW_clear = 1'b0;
```

取值含义：

- `FD_clear=1`：清空 D 级，用于清空延迟槽
- `DE_clear=1`：清空 E 级，用于 D_stall 插气泡
- `EM_clear=1`：清空 M 级，用于 E 级解析的控制指令清空后续
- `MW_clear=1`：清空 W 级，用于 M 级解析的控制指令清空后续

当前设计只有 `D_stall` 时清 E 级；不包含分支/跳转清延迟槽逻辑。

---

## 八、各流水级 Controller 实际使用的信号

| 流水级 | 使用的控制信号 |
|---|---|
| D | `NPC_sel`、`RegDst`、`EXTop`、`RegRa`、`Type`、`t_rs`、`t_rt`、`t` |
| E | `ALUsrc`、`Type`、`t_rs`、`t_rt`、`t` |
| M | `MemWrite`、`Type`、`t_rs`、`t_rt`、`t` |
| W | `RegWrite`、`MemtoReg`、`PCtoReg`、`Type`、`t_rs`、`t_rt`、`t` |

因此修改 `Controller` 时，虽然 D 级也会译出 `RegWrite` 等信号，但最终写回使用的是 W 级重新译码得到的 `W_RegWrite/W_MemtoReg/W_PCtoReg`。新增指令时必须保证它在 W 级也能被正确译码。