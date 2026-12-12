# Controller各信号

### Controller

Controller的任务是在译码阶段(D)根据opcode和funct字段生成控制信号。

#### RegDst(写寄存器号选择)

用于决定写入目标寄存器来自`rt`字段(20:16)还是`rd`字段(15:11)

- `0`: 选择`rt`, A3 = rt
- `1`: 选择`rd`, A3 = rd，默认
- `X`: 无关

#### RegWrite(寄存器写使能)

控制是否在写回阶段(W)把结果写回GRF

- `1`: W级写寄存器
- `0`: 不写寄存器

#### ALUsrc(ALU inputB来源控制)

选择ALU的第二个操作数来源

- `0`: 来自寄存器GRF[rt]，E_inputB = E_fixedRD2
- `1`: 来自扩展后的立即数，E_inputB = E_ext32

#### MemRead(内存读使能)

控制M阶段是否从内存读数据

- `1`: 读存储器，仅`sw`用到
- `0`: 不读存储器

#### MemWrite(内存写使能)

控制M阶段是否写数据到内存

- `1`: 写存储器，仅`sw`置1

- `0`: 不写存储器

#### MemtoReg(内存写数据来源)

在W阶段控制写GRF的数据来源

- `0`: 写ALU结果`W_outputA`
- `1`: 写DM读出数据`W_data`用于`lw`

#### NPC_sel\[2:0](选择NPC)

用于选择NPC来源

- `000`: PC+4顺序执行
- `001`: J型目标
- `010`: 跳转到`rs`,用于`jr/jalr`
- `011`: 条件分支，`F_PC + sign_ext(imm16<<2)`，仅当`zero`=1时取目标

#### EXTop

立即数扩展方式

- `1` : 符号扩展，用于`addi,addiu,lw,sw`
- `0`: 零扩展，用于`andi,ori,xori,lui`

#### PCtoReg(链接值选择)

- `1`: 写回`W_PCplus8`，用于`jal/jalr`
- `0`: 写ALU或DM数据

#### RegRa

强制写`$31`

#### Type\[5:0] 内部ALU/CMP操作码

#### t_rs\[3:0]，t_rt\[3:0]

从D级起rs被读取周期数

- `4'hf`: 不使用`rs`
- `4'h0`: D级使用，如`beq/bne/jr/jalr`
- `4'h1`: E级使用，如普通ALU/I型
- `4'h2`: M级使用，如`sw`的`rt`存储数据

#### t\[3:0]

从D级起结果什么时候可以用于前递

- `4'hf`: 不产生写回结果
- `4'h0`: D级可用
- `4'h2`: 普通ALU结果
- `4'h3`: lw的DM数据