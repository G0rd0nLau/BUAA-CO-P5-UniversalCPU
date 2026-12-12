# 流水寄存器各信号

本项目共有 4 个流水寄存器：`FDreg`、`DEreg`、`EMreg`、`MWreg`，分别对应 F→D、D→E、E→M、M→W 的流水线边界。它们结构相同，都是：

```verilog
always @(posedge clk) begin
    if (reset | xx_clear) begin
        // 全部输出清零
    end
    else if (xx_en) begin
        // 输出 <= 输入
    end
end
```

即**同步复位、同步清空、同步使能**。优先级：`reset | xx_clear` 高于 `xx_en`。

下面按模块说明。注意输出信号的 `xx_` 前缀与输入信号的 `yy_` 前缀是成对的，例如 `FDreg` 输入 `F_Instr`、输出 `D_Instr`。

---

## 一、FDreg：F→D 流水寄存器

### 模块功能

在每个时钟沿把 F 级取到的指令、`PC+8`、`PC` 锁存到 D 级，供译码和读寄存器使用。

### 输入信号

| 信号 | 作用 | 来源 |
|---|---|---|
| `clk` | 时钟 | 顶层 |
| `reset` | 同步复位，清空 D 级 | 顶层 |
| `FD_en` | F→D 使能 | `assign FD_en = (D_stall) ? 1'b0 : 1'b1;` |
| `FD_clear` | F→D 清空 | 用于清空延迟槽，`BGEZALL` 不取分支时置 1 |
| `F_Instr[31:0]` | F 级指令 | IM 输出 |
| `F_PCplus8[31:0]` | F 级 `PC+8` | `F_PC + 8` |
| `F_PC[31:0]` | F 级 PC | `PC` 模块输出 |

### 输出信号

| 信号 | 作用 | 值含义 |
|---|---|---|
| `D_Instr[31:0]` | D 级指令 | 正常时为 `F_Instr`；`reset/FD_clear` 时为 `32'h00000000`（NOP） |
| `D_PCplus8[31:0]` | D 级 `PC+8` | 随流水一路传到 W 级，用于链接写回 |
| `D_PC[31:0]` | D 级 PC | 随流水传到 W 级，作为 GRF 写日志中的指令地址 |

### 取值说明

- `FD_en = 1`：D 级装入 F 级当前内容
- `FD_en = 0`：D 级保持原值，用于 `D_stall` 时冻结，防止同一条指令被重复译码
- `FD_clear = 1`：D 级装入 `32'h00000000`，即 NOP；用于 `BGEZALL` 不取分支时清空延迟槽
- `reset = 1`：D 级清零

### 时序行为

```verilog
if (reset | FD_clear) begin
    D_Instr <= 32'h00000000;
    D_PCplus8 <= 32'h00000000;
    D_PC <= 32'h00000000;
end
else if (FD_en) begin
    D_Instr <= F_Instr;
    D_PCplus8 <= F_PCplus8;
    D_PC <= F_PC;
end
```

---

## 二、DEreg：D→E 流水寄存器

### 模块功能

在每个时钟沿把 D 级译码得到的结果锁存到 E 级：

- 指令、`PC+8`、`PC`
- 源操作数 `RD1/RD2`
- 目标寄存器号 `A3`
- 扩展立即数 `ext32`

### 输入信号

| 信号 | 作用 | 来源 |
|---|---|---|
| `clk` | 时钟 | 顶层 |
| `reset` | 同步复位，清空 E 级 | 顶层 |
| `DE_en` | D→E 使能 | 当前恒为 `1'b1` |
| `DE_clear` | D→E 清空 | `assign DE_clear = (D_stall) ? 1'b1 : 1'b0;` |
| `D_Instr[31:0]` | D 级指令 | `FDreg` 输出 |
| `D_PCplus8[31:0]` | D 级 `PC+8` | `FDreg` 输出 |
| `D_PC[31:0]` | D 级 PC | `FDreg` 输出 |
| `D_RD1[31:0]` | **修正后**的 `rs` 值 | 顶层接 `D_fixedRD1` |
| `D_RD2[31:0]` | **修正后**的 `rt` 值 | 顶层接 `D_fixedRD2` |
| `D_A3[4:0]` | D 级目标寄存器号 | `RegRa/RegDst` 选择后 |
| `D_ext32[31:0]` | 扩展立即数 | `EXT` 输出 |

### 输出信号

| 信号 | 作用 | 值含义 |
|---|---|---|
| `E_Instr[31:0]` | E 级指令 | 正常为 `D_Instr`；`reset/DE_clear` 为 NOP |
| `E_PCplus8[31:0]` | E 级 `PC+8` | 继续向后传 |
| `E_PC[31:0]` | E 级 PC | 继续向后传 |
| `E_RD1[31:0]` | E 级 `rs` 初值 | 接 `D_fixedRD1`，进入 E 级后还会被 `E_fixedRD1` 再次前递修正 |
| `E_RD2[31:0]` | E 级 `rt` 初值 | 接 `D_fixedRD2`，进入 E 级后还会被 `E_fixedRD2` 再次前递修正 |
| `E_A3[4:0]` | E 级目标寄存器号 | 继续向后传，用于前递匹配 |
| `E_ext32[31:0]` | E 级扩展立即数 | ALU B 端口在 `ALUsrc=1` 时使用 |

### 关键点：锁存的是修正值，不是原始 GRF 读出值

顶层例化：

```verilog
DEreg DEreg (
    ...
    .D_RD1(D_fixedRD1),
    .D_RD2(D_fixedRD2),
    ...
);
```

`D_fixedRD1/D_fixedRD2` 已经过 D 级前递修正，选择优先级为：

```verilog
E_PCplus8 > M_PCplus8 > M_outputA > W_WD_Reg > 原始 GRF
```

因此 `DEreg` 锁存的是“D 级这一刻能拿到的最新值”，不是 `GRF[D_A1]/GRF[D_A2]` 的原始读出值。

### 取值说明

- `DE_en = 1`：D 级结果装入 E 级
- `DE_clear = 1`：E 级清零，即插入气泡。此时 `E_Instr = NOP`，`E_A3 = 0`，不会误写 GRF、不会误前递、不会误写 DM
- `D_stall = 1` 时 `DE_clear = 1`：冻结 PC/FD，同时清 E 级插气泡，等前递数据就绪后再继续

### 时序行为

```verilog
if (reset | DE_clear) begin
    E_Instr <= 32'h00000000;
    E_PCplus8 <= 32'h00000000;
    E_PC <= 32'h00000000;
    E_RD1 <= 32'h00000000;
    E_RD2 <= 32'h00000000;
    E_A3 <= 5'b00000;
    E_ext32 <= 32'h00000000;
end
else if (DE_en) begin
    E_Instr <= D_Instr;
    E_PCplus8 <= D_PCplus8;
    E_PC <= D_PC;
    E_RD1 <= D_RD1;
    E_RD2 <= D_RD2;
    E_A3 <= D_A3;
    E_ext32 <= D_ext32;
end
```

---

## 三、EMreg：E→M 流水寄存器

### 模块功能

在每个时钟沿把 E 级执行结果锁存到 M 级：

- 指令、`PC+8`、`PC`
- ALU 输出 `outputA`
- **修正后**的 `RD2`
- 目标寄存器号 `A3`

### 输入信号

| 信号 | 作用 | 来源 |
|---|---|---|
| `clk` | 时钟 | 顶层 |
| `reset` | 同步复位，清空 M 级 | 顶层 |
| `EM_en` | E→M 使能 | 当前恒为 `1'b1` |
| `EM_clear` | E→M 清空 | 当前恒为 `1'b0` |
| `E_Instr[31:0]` | E 级指令 | `DEreg` 输出 |
| `E_PCplus8[31:0]` | E 级 `PC+8` | `DEreg` 输出 |
| `E_PC[31:0]` | E 级 PC | `DEreg` 输出 |
| `E_outputA[31:0]` | ALU 结果 | `ALU` 输出 |
| `E_RD2[31:0]` | **修正后**的 `rt` 值 | 顶层接 `E_fixedRD2` |
| `E_A3[4:0]` | E 级目标寄存器号 | `DEreg` 输出 |

### 输出信号

| 信号 | 作用 | 值含义 |
|---|---|---|
| `M_Instr[31:0]` | M 级指令 | 正常为 `E_Instr`；`reset/EM_clear` 为 NOP |
| `M_PCplus8[31:0]` | M 级 `PC+8` | 继续向后传 |
| `M_PC[31:0]` | M 级 PC | 用于 DM 写日志打印 |
| `M_outputA[31:0]` | M 级 ALU 结果 | 作为 `M_addr` 访存地址；也作为普通 ALU 结果前递源 |
| `M_RD2[31:0]` | M 级 `rt` 值 | 作为 `sw` 的存储数据初值，被 `M_fixedRD2` 修正后写入 DM |
| `M_A3[4:0]` | M 级目标寄存器号 | 继续向后传，用于前递匹配 |

### 关键点：锁存的是修正后的 `RD2`

顶层例化：

```verilog
EMreg EMreg (
    ...
    .E_RD2(E_fixedRD2),
    ...
);
```

`E_fixedRD2` 已经过 E 级前递修正：

```verilog
E_fixedRD2 = M_PCplus8 > M_outputA > W_WD_Reg > E_RD2
```

因此 M 级的 `M_RD2` 是“E 级执行时能拿到的最新 `rt` 值”。注意 `E_fixedRD2` 修正时 M/W 级生产者可能还没真正产生结果，但 `D_stall` 机制会保证前递数据来得及。`sw` 的存储数据最终由 `M_fixedRD2` 再修正一次：

```verilog
assign M_WD_Mem = M_fixedRD2;
```

### 取值说明

- `EM_en = 1`：E 级结果装入 M 级
- `EM_clear = 1`：M 级清零，用于在 E 级解析的控制指令清空 M 级
- `EM_clear = 0`（当前默认）：正常流水

### 时序行为

```verilog
if (reset | EM_clear) begin
    M_Instr <= 32'h00000000;
    M_PCplus8 <= 32'h00000000;
    M_PC <= 32'h00000000;
    M_outputA <= 32'h00000000;
    M_RD2 <= 32'h00000000;
    M_A3 <= 5'b00000;
end
else if (EM_en) begin
    M_Instr <= E_Instr;
    M_PCplus8 <= E_PCplus8;
    M_PC <= E_PC;
    M_outputA <= E_outputA;
    M_RD2 <= E_RD2;
    M_A3 <= E_A3;
end
```

---

## 四、MWreg：M→W 流水寄存器

### 模块功能

在每个时钟沿把 M 级访存结果锁存到 W 级：

- 指令、`PC+8`、`PC`
- 目标寄存器号 `A3`
- ALU 结果 `outputA`
- DM 读出数据 `data`

W 级用这些数据选择 `W_WD_Reg`，在时钟沿写回 GRF。

### 输入信号

| 信号 | 作用 | 来源 |
|---|---|---|
| `clk` | 时钟 | 顶层 |
| `reset` | 同步复位，清空 W 级 | 顶层 |
| `MW_en` | M→W 使能 | 当前恒为 `1'b1` |
| `MW_clear` | M→W 清空 | 当前恒为 `1'b0` |
| `M_Instr[31:0]` | M 级指令 | `EMreg` 输出 |
| `M_PCplus8[31:0]` | M 级 `PC+8` | `EMreg` 输出 |
| `M_PC[31:0]` | M 级 PC | `EMreg` 输出 |
| `M_A3[4:0]` | M 级目标寄存器号 | `EMreg` 输出 |
| `M_outputA[31:0]` | M 级 ALU 结果 | `EMreg` 输出 |
| `M_data[31:0]` | DM 读出数据 | `DM` 输出，异步读 |

### 输出信号

| 信号 | 作用 | 值含义 |
|---|---|---|
| `W_Instr[31:0]` | W 级指令 | 正常为 `M_Instr`；`reset/MW_clear` 为 NOP |
| `W_PCplus8[31:0]` | W 级 `PC+8` | 用于 `jal/jalr/bgezall` 链接写回 |
| `W_PC[31:0]` | W 级 PC | 作为 GRF 写日志中的指令地址 |
| `W_A3[4:0]` | W 级目标寄存器号 | GRF 写端口 `A3` |
| `W_outputA[31:0]` | W 级 ALU 结果 | `W_MemtoReg=0 && W_PCtoReg=0` 时写回 |
| `W_data[31:0]` | W 级 DM 数据 | `W_MemtoReg=1` 时写回，用于 `lw` |

### W 级写回数据选择

```verilog
assign W_WD_Reg = (W_PCtoReg) ? W_PCplus8 :
                  (W_MemtoReg) ? W_data : W_outputA;
```

取值含义：

- `W_PCtoReg = 1`：写 `W_PCplus8`，用于 `jal/jalr/bgezall`
- `W_MemtoReg = 1`：写 `W_data`，用于 `lw`
- 否则：写 `W_outputA`，普通 ALU 结果

### 取值说明

- `MW_en = 1`：M 级结果装入 W 级
- `MW_clear = 1`：W 级清零，用于在 M 级解析的控制指令清空 W 级
- `MW_clear = 0`（当前默认）：正常流水

### 时序行为

```verilog
if (reset | MW_clear) begin
    W_Instr <= 32'h00000000;
    W_PCplus8 <= 32'h00000000;
    W_PC <= 32'h00000000;
    W_A3 <= 5'b00000;
    W_outputA <= 32'h00000000;
    W_data <= 32'h00000000;
end
else if (MW_en) begin
    W_Instr <= M_Instr;
    W_PCplus8 <= M_PCplus8;
    W_PC <= M_PC;
    W_A3 <= M_A3;
    W_outputA <= M_outputA;
    W_data <= M_data;
end
```

---

## 五、四个流水寄存器对照

| 流水寄存器 | 输入前缀 | 输出前缀 | 使能信号 | 清空信号 | 当前使能值 | 当前清空值 |
|---|---|---|---|---|---|---|
| `FDreg` | `F_` | `D_` | `FD_en` | `FD_clear` | `!D_stall` | `BGEZALL && D_zero==0 && !D_stall` |
| `DEreg` | `D_` | `E_` | `DE_en` | `DE_clear` | 恒 `1` | `D_stall` |
| `EMreg` | `E_` | `M_` | `EM_en` | `EM_clear` | 恒 `1` | 恒 `0` |
| `MWreg` | `M_` | `W_` | `MW_en` | `MW_clear` | 恒 `1` | 恒 `0` |

---

## 六、复位/清空/使能优先级

四个寄存器内部逻辑完全一致：

```verilog
if (reset | xx_clear) begin
    // 清零，优先级最高
end
else if (xx_en) begin
    // 正常打拍
end
// 否则保持
```

因此：

- `reset` 与 `xx_clear` 同时为 1：清零
- `xx_clear = 1`：清零，不管 `xx_en`
- `xx_clear = 0 && xx_en = 1`：装入输入
- `xx_clear = 0 && xx_en = 0`：保持当前值

清零后的输出都是“安全 NOP 状态”：

- `xx_Instr = 32'h00000000`
- `xx_A3 = 5'b00000`
- 数据字段全 0

这样后续级不会误写 GRF、不会误写 DM、不会误匹配前递。

---

## 七、新增自定义指令时对流水寄存器的考虑

### 1. 执行延迟槽

若新控制指令在 D 级解析并保留延迟槽：

- 保持 `FD_clear = 0`
- 保持 `DE_clear = D_stall`
- 不需要改 `EM_clear/MW_clear`

延迟槽指令会正常经 `FDreg` 进入 D 级并继续流水。

### 2. 清空延迟槽

若新控制指令要求不执行延迟槽，并是 D 级解析：

- 只改 `FD_clear`，在控制指令位于 D 级且确实跳转时置 1
- **不要**清 `DE_clear`，否则会把控制指令自身清掉，导致链接写回丢失
- `FD_clear` 与 `D_stall` 必须互斥：`D_stall=1` 时应冻结 PC/FD，不应清延迟槽

### 3. E 级解析的控制指令

若自定义控制指令在 E 级才决定跳转并要清后续：

- 清 D 和 F：`DE_clear + FD_clear`
- 同时需要把 `NPC_sel` 或目标选择前移到 E 级，并让 PC 取 E 级目标
- 当前代码没有 E 级控制转移通路，需要扩展

### 4. M 级解析的控制指令

若自定义控制指令在 M 级才决定跳转并要清后续：

- 清 E、D、F：`EM_clear + DE_clear + FD_clear`
- 同样需要把跳转目标和 `NPC_sel` 前移到 M 级
- 当前代码没有 M 级控制转移通路，需要扩展

### 5. 链接值写回

新增链接指令时：

- 必须让 `PCtoReg=1`，使 W 级写 `W_PCplus8`
- 必须在 `mips.v` 的 `E_isPCplus8/M_isPCplus8` 中加入该指令的 `Type`，否则后续指令读 `$31` 时可能前递到 ALU 结果而不是 `PC+8`
- 这正是你 `BGEZALL` WA 的根因：`M_isPCplus8` 里误用了 `E_type`，应改为 `M_type`

---

## 八、常见错误清单

| 错误 | 后果 |
|---|---|
| `D_RD1/D_RD2` 直接接 `D_RD1/D_RD2` 原始 GRF 值，而不是 `D_fixedRD1/D_fixedRD2` | 丢失 D 级前递，数据相关时读到旧值 |
| `E_RD2` 直接接 `E_RD2`，而不是 `E_fixedRD2` | 丢失 E 级前递，`sw` 存储数据或 ALU 操作数错误 |
| `FD_clear` 与控制指令条件不互斥 `D_stall` | 停顿期间误清延迟槽，丢指令 |
| 用 `DE_clear` 清控制指令自身 | 链接写回或控制指令后续行为丢失 |
| `M_isPCplus8` 用 `E_type` 而不是 `M_type` | M 级链接值前递错误，读到 ALU 的 0 |
| `FD_clear` 在控制指令不跳转时也置 1 | 顺序执行时丢指令 |
| `DE_clear` 在正常流水时恒为 1 | 流水线永远插气泡，功能可能正确但性能极差或控制指令无法推进 |