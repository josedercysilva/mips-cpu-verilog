# Guia Técnico de Arquitetura e Código-Fonte (`ARCHITECTURE.md`)

Este documento explica **como o código-fonte do repositório funciona de ponta a ponta**: a microarquitetura em Verilog HDL do processador MIPS de 32 bits com pipeline de 5 estágios, o tratamento de *hazards*, a comparação com as variantes Monociclo e Pipeline sem *hazards*, os testbenches, a verificação formal SVA, o SoC embarcado na placa **Terasic DE10-Lite** e a automação via `Makefile`.

---

## Sumário

1. [Mapa Geral do Repositório e Fluxo entre Camadas](#1-mapa-geral-do-repositório-e-fluxo-entre-camadas)
2. [Anatomia do Núcleo Pipeline (`src/`)](#2-anatomia-do-núcleo-pipeline-src)
3. [Resolução de Hazards em Detalhe (`src/hazard/` e `src/pipeline/`)](#3-resolução-de-hazards-em-detalhe-srchazard-e-srcpipeline)
4. [Repertório de Instruções (16 Instruções), Controle e Memória](#4-repertório-de-instruções-16-instruções-controle-e-memória)
5. [As 3 Variantes Arquiteturais no Código e Resultados Comparativos](#5-as-3-variantes-arquiteturais-no-código-e-resultados-comparativos)
6. [Firmwares, Testbenches e Verificação Formal (`assembly-mips/`, `tb/`, `formal_test/`)](#6-firmwares-testbenches-e-verificação-formal-assembly-mips-tb-formal_test)
7. [Camada FPGA DE10-Lite e Simulador Visual (`fpga/`, `simulacao/`)](#7-camada-fpga-de10-lite-e-simulador-visual-fpga-simulacao)
8. [Sistema de Build, Makefiles e Scripts (`Makefile`, `scripts/`, `quartus/`)](#8-sistema-de-build-makefiles-e-scripts-makefile-scripts-quartus)

---

## 1. Mapa Geral do Repositório e Fluxo entre Camadas

O repositório foi estruturado para isolar o **núcleo RTL puro** (`src/`) das camadas de **verificação** (`tb/`, `formal_test/`), **comparação arquitetural** (`monociclo/`, `pipeline_sem_hazard/`) e **prototipação em FPGA** (`fpga/`, `simulacao/`).

![Mapa geral do repositório e fluxo entre camadas](docs/diagramas/mapa_camadas_repositorio.svg)

---

## 2. Anatomia do Núcleo Pipeline (`src/`)

O processador implementado em [`src/mips_pipeline_top.v`](src/mips_pipeline_top.v) segue o modelo clássico de 5 estágios síncronos (**IF**, **ID**, **EX**, **MEM**, **WB**) com arquitetura **Harvard** (ROM de instruções e RAM de dados separadas).

![Datapath completo do MIPS Pipeline de 5 estágios com controle de hazards](docs/diagramas/arquitetura_pipeline_mips.svg)

### Inventário dos 20 Módulos Parametrizados (19 Submódulos + Top-Level)

Todos os 20 módulos em `src/` (19 submódulos + `mips_pipeline_top.v`) declaram `parameter` para larguras de barramento, endereços e profundidades:

| Subpasta | Módulo | Parâmetros Principais | Responsabilidade |
| :--- | :--- | :--- | :--- |
| **`src/`** | [`mips_pipeline_top.v`](src/mips_pipeline_top.v) | `DATA_WIDTH=32`, `ADDR_WIDTH=32`, `MEM_DEPTH=256`, `INIT_FILE` | Integração dos 5 estágios, `next_pc`, *forwarding* e *flushes* |
| **`src/datapath/`** | [`pc.v`](src/datapath/pc.v) | `DATA_WIDTH=32` | Registrador de PC com `reset` e `enable` (`pc_write`) |
| **`src/datapath/`** | [`adder.v`](src/datapath/adder.v) | `DATA_WIDTH=32` | Somador combinacional (`PC+4` e alvo de *branch*) |
| **`src/datapath/`** | [`alu.v`](src/datapath/alu.v) | `DATA_WIDTH=32`, `ALU_CTRL_WIDTH=4` | ULA (`AND`, `OR`, `ADD`, `SLL`, `SUB`, `SLT`, `NOR`) + `zero` |
| **`src/datapath/`** | [`reg_file.v`](src/datapath/reg_file.v) | `DATA_WIDTH=32`, `ADDR_WIDTH=5`, `NUM_REGS=32` | Banco de 32 registradores com leitura combinacional, escrita síncrona e proteção `$0` |
| **`src/datapath/`** | [`sign_extend.v`](src/datapath/sign_extend.v) | `IN_WIDTH=16`, `OUT_WIDTH=32` | Extensão de sinal de 16 para 32 bits |
| **`src/datapath/`** | [`mux2to1.v`](src/datapath/mux2to1.v), [`mux3to1.v`](src/datapath/mux3to1.v), [`mux4to1.v`](src/datapath/mux4to1.v) | `DATA_WIDTH=32` | Multiplexadores parametrizados |
| **`src/control/`** | [`main_control.v`](src/control/main_control.v) | `OPCODE_WIDTH=6`, `ALU_OP_WIDTH=2` | Decodificação do `opcode` (`[31:26]`) |
| **`src/control/`** | [`alu_control.v`](src/control/alu_control.v) | `ALU_OP_WIDTH=2`, `FUNCT_WIDTH=6`, `ALU_CTRL_WIDTH=4` | Decodificação de `alu_op` + `funct` (`[5:0]`) e sinal `jr` |
| **`src/control/`** | [`control_unit.v`](src/control/control_unit.v) | `OPCODE_WIDTH=6`, `FUNCT_WIDTH=6`, `ALU_CTRL_WIDTH=4` | Encapsula `main_control` + `alu_control` (usado no Monociclo e na verificação formal; no pipeline ficam separados entre ID e EX) |
| **`src/memory/`** | [`instr_mem.v`](src/memory/instr_mem.v) | `DATA_WIDTH=32`, `ADDR_WIDTH=32`, `MEM_DEPTH=256`, `INIT_FILE` | ROM assíncrona (`rom[addr[9:2]]`) carregada via `$readmemb` |
| **`src/memory/`** | [`data_mem.v`](src/memory/data_mem.v) | `DATA_WIDTH=32`, `ADDR_WIDTH=32`, `MEM_DEPTH=256` | RAM (`ram[addr[9:2]]`), leitura combinacional e escrita síncrona |
| **`src/pipeline/`** | [`pipe_if_id.v`](src/pipeline/pipe_if_id.v) | `DATA_WIDTH=32`, `ADDR_WIDTH=32` | Registra `PC+4` e `instr` com `enable` e `flush` prioritário |
| **`src/pipeline/`** | [`pipe_id_ex.v`](src/pipeline/pipe_id_ex.v) | `DATA_WIDTH=32`, `ADDR_WIDTH=32`, `REG_ADDR_WIDTH=5`, `ALU_OP_WIDTH=2` | Registra operandos, imediato, `shamt`, `rs/rt/rd`, `PC+4` e controles |
| **`src/pipeline/`** | [`pipe_ex_mem.v`](src/pipeline/pipe_ex_mem.v) | `DATA_WIDTH=32`, `ADDR_WIDTH=32`, `REG_ADDR_WIDTH=5` | Registra resultado da ULA, `write_data`, `write_reg`, alvo, `zero` e controles |
| **`src/pipeline/`** | [`pipe_mem_wb.v`](src/pipeline/pipe_mem_wb.v) | `DATA_WIDTH=32`, `ADDR_WIDTH=32`, `REG_ADDR_WIDTH=5` | Registra `read_data`, `alu_result`, `PC+4`, `write_reg` e controles `WB` |
| **`src/hazard/`** | [`forwarding_unit.v`](src/hazard/forwarding_unit.v) | `REG_ADDR_WIDTH=5` | Resolve conflitos RAW (`EX/MEM > MEM/WB`) |
| **`src/hazard/`** | [`hazard_detection_unit.v`](src/hazard/hazard_detection_unit.v) | `REG_ADDR_WIDTH=5` | Detecta *Load-Use* e gera *stall* (`1` bolha) |

### Passeio Estágio a Estágio em `mips_pipeline_top.v`

1. **IF (*Instruction Fetch*):**
   - `pc` registra `if_pc` (zera no `reset`) e só atualiza quando `pc_write == 1`.
   - `instr_mem` lê `rom[if_pc[9:2]]` de forma combinacional.
   - A seleção de `next_pc` segue **ordem estrita de prioridade**:
     1. `ex_branch_taken` → `ex_branch_target` *(desvio condicional no EX tem prioridade sobre salto especulativo no ID)*
     2. `ex_jr` → `ex_forward_a_data` *(`jr $ra` já com forwarding aplicado)*
     3. `id_jump_taken` (`id_jump & ~control_mux_sel`) → `id_pc_jump` *(`j` / `jal` resolvidos no ID)*
     4. Padrão → `if_pc_plus_4`
2. **ID (*Instruction Decode*):**
   - `main_control` decodifica `id_opcode` no estágio **ID**, enquanto `alu_control` é instanciado no estágio **EX** lendo `ex_sign_ext_imm[5:0]` (`funct`).
   - `reg_file` entrega a leitura combinacional pura, e os dois multiplexadores externos em `mips_pipeline_top.v` implementam o **write-through (`WB -> ID`)**: se `wb_reg_write` está ativo no mesmo registrador lido (`!= 0`), a leitura já recebe `wb_write_data` no mesmo ciclo (o que permite a `pipeline_sem_hazard/` reutilizar o mesmo `reg_file.v` sem esse *bypass*).
   - No `reset`, `reg_file` inicializa `$sp = 256` (`$29`), `$a0 = 0` (`$4`) e `$a1 = 5` (`$5`) para execução *bare-metal* direta do `sort.bin`.
   - `hazard_detection_unit` monitora `id_ex_mem_read` contra `if_id_rs` / `if_id_rt`; quando `control_mux_sel == 1`, zera os sinais de controle enviados ao `pipe_id_ex` e bloqueia `id_jump_taken`.
3. **EX (*Execute*):**
   - `forwarding_unit` seleciona entre o valor vindo de `ID/EX` (`2'b00`), `MEM/WB` (`2'b01`) e `EX/MEM` (`2'b10`).
   - **Detalhe crítico (`jal -> jr $ra`):** `mem_forward_data = (mem_mem_to_reg == 2'b10) ? mem_pc_plus_4 : mem_alu_result`. Assim, se um `jal` estiver em `EX/MEM` e o próximo ciclo já executar `jr $ra`, o endereço de retorno `PC+4` é encaminhado corretamente para `next_pc`.
   - `alu` executa com `sub_op = (alu_ctrl == 4'b0110) || (alu_ctrl == 4'b0111)` (`SUB` e `SLT`) e gera `ex_zero = ~|ex_alu_result`.
   - `ex_branch_taken = (ex_branch & ex_zero) | (ex_bne & ~ex_zero)`.
4. **MEM (*Memory Access*):**
   - `data_mem` lê `ram[addr[9:2]]` quando `mem_read == 1` e grava `write_data` na borda de subida (`posedge clk`) quando `mem_write == 1`.
   - Inicializa `ram[0..4]` com `[88, 15, 42, 7, 99]` para o benchmark *Bubble Sort*.
5. **WB (*Write-Back*):**
   - Mux 3:1 `mem_to_reg`: `2'b00` (`wb_alu_result`), `2'b01` (`wb_read_data`) ou `2'b10` (`wb_pc_plus_4` para `jal`).

---

## 3. Resolução de Hazards em Detalhe (`src/hazard/` e `src/pipeline/`)

### Forwarding Unit ([`forwarding_unit.v`](src/hazard/forwarding_unit.v))
- **Operando A (`id_ex_rs`) e Operando B (`id_ex_rt`):**
  - `2'b10` (**EX/MEM**): `ex_mem_reg_write && (ex_mem_write_reg != 0) && (ex_mem_write_reg == id_ex_rs/rt)`
  - `2'b01` (**MEM/WB**): `mem_wb_reg_write && (mem_wb_write_reg != 0) && (mem_wb_write_reg == id_ex_rs/rt)` *(somente se EX/MEM não casar)*
  - `2'b00`: sem forwarding (usa operando lido em `ID/EX`).

### Hazard Detection Unit ([`hazard_detection_unit.v`](src/hazard/hazard_detection_unit.v))
- Condição *Load-Use*: `id_ex_mem_read && (id_ex_rt != 0) && ((id_ex_rt == if_id_rs) || (id_ex_rt == if_id_rt))`.
- Ação: `pc_write = 0`, `if_id_write = 0` e `control_mux_sel = 1` (injeta 1 bolha NOP em `ID/EX`).

### Flushes de Controle (`pipe_if_id` e `pipe_id_ex`)
- **Saltos incondicionais (`j`, `jal` no ID):** `if_id_flush = id_jump_taken` → descarta **1** instrução especulativa.
- **Desvios condicionais (`beq`, `bne`) e `jr` no EX:** `if_id_flush = 1` e `id_ex_flush = 1` → descarta **2** instruções especulativas.

---

## 4. Repertório de Instruções (16 Instruções), Controle e Memória

O processador suporta **exatamente 16 instruções**, decodificadas por [`main_control.v`](src/control/main_control.v) e [`alu_control.v`](src/control/alu_control.v):

| Instrução | Tipo | `opcode` | `funct` | `alu_op` | `alu_ctrl` | `reg_dst` | `mem_to_reg` | `alu_src` | `reg_write` | `mem_read` | `mem_write` | Fluxo |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `sll` | R | `000000` | `000000` | `10` | `0011` (`SLL`) | `01` (`rd`) | `00` | `0` | `1` | `0` | `0` | `PC+4` |
| `jr` | R | `000000` | `001000` | `10` | `0000` | `01` | `00` | `0` | `0`* | `0` | `0` | `jr=1` |
| `add` | R | `000000` | `100000` | `10` | `0010` (`ADD`) | `01` (`rd`) | `00` | `0` | `1` | `0` | `0` | `PC+4` |
| `sub` | R | `000000` | `100010` | `10` | `0110` (`SUB`) | `01` (`rd`) | `00` | `0` | `1` | `0` | `0` | `PC+4` |
| `and` | R | `000000` | `100100` | `10` | `0000` (`AND`) | `01` (`rd`) | `00` | `0` | `1` | `0` | `0` | `PC+4` |
| `or` | R | `000000` | `100101` | `10` | `0001` (`OR`) | `01` (`rd`) | `00` | `0` | `1` | `0` | `0` | `PC+4` |
| `nor` | R | `000000` | `100111` | `10` | `1100` (`NOR`) | `01` (`rd`) | `00` | `0` | `1` | `0` | `0` | `PC+4` |
| `slt` | R | `000000` | `101010` | `10` | `0111` (`SLT`) | `01` (`rd`) | `00` | `0` | `1` | `0` | `0` | `PC+4` |
| `j` | J | `000010` | — | `00` | `0010` | `00` | `00` | `0` | `0` | `0` | `0` | `jump=1` |
| `jal` | J | `000011` | — | `00` | `0010` | `10` (`$31`) | `10` (`PC+4`) | `0` | `1` | `0` | `0` | `jump=1, jal=1` |
| `beq` | I | `000100` | — | `01` | `0110` (`SUB`) | `00` | `00` | `0` | `0` | `0` | `0` | `branch=1` |
| `bne` | I | `000101` | — | `01` | `0110` (`SUB`) | `00` | `00` | `0` | `0` | `0` | `0` | `bne=1` |
| `addi` | I | `001000` | — | `00` | `0010` (`ADD`) | `00` (`rt`) | `00` | `1` | `1` | `0` | `0` | `PC+4` |
| `slti` | I | `001010` | — | `11` | `0111` (`SLT`) | `00` (`rt`) | `00` | `1` | `1` | `0` | `0` | `PC+4` |
| `lw` | I | `100011` | — | `00` | `0010` (`ADD`) | `00` (`rt`) | `01` (`RAM`) | `1` | `1` | `1` | `0` | `PC+4` |
| `sw` | I | `101011` | — | `00` | `0010` (`ADD`) | `00` | `00` | `1` | `0` | `0` | `1` | `PC+4` |

*\*Nota: o hardware zera explicitamente `reg_write` para `jr` (`id_reg_write_raw & ~id_is_jr` em `mips_pipeline_top.v` e `reg_write_wire & ~jr` em `control_unit.v`), evitando falsos gatilhos na `forwarding_unit`.*

- **Convenção de registradores no *Bubble Sort*:** `$a0` (`$4`) = base de `v`, `$a1` (`$5`) = `n` ou `k`, `$s0` (`$16`) = `i`, `$s1` (`$17`) = `j`, `$sp` (`$29`) = ponteiro de pilha (`256`), `$ra` (`$31`) = endereço de retorno.

---

## 5. As 3 Variantes Arquiteturais no Código e Resultados Comparativos

1. **Monociclo ([`monociclo/`](monociclo/)):** [`mips_monociclo_top.v`](monociclo/src/mips_monociclo_top.v) + [`datapath_monociclo.v`](monociclo/src/datapath_monociclo.v) executam cada instrução em 1 ciclo, limitando $F_{\max}$ pelo caminho crítico combinado.
2. **Pipeline sem Controle de Hazards ([`pipeline_sem_hazard/`](pipeline_sem_hazard/)):** [`mips_pipeline_no_hazard_top.v`](pipeline_sem_hazard/mips_pipeline_no_hazard_top.v) reutiliza os mesmos submódulos de `src/`, porém fixa `enable=1` e `flush=0` nos registradores de pipeline, sem `forwarding_unit`, sem `hazard_detection_unit` e sem *bypass* `WB -> ID`. O montador [`montar_sem_hazard.py`](pipeline_sem_hazard/montar_sem_hazard.py) gera [`sort_nops.bin`](pipeline_sem_hazard/sort_nops.bin) (bolhas mecânicas) e [`sort_reordenado.bin`](pipeline_sem_hazard/sort_reordenado.bin) (reordenamento + `nop`s).
3. **Pipeline com Controle de Hazards ([`src/`](src/)):** resolve todos os conflitos em hardware sem alterar o binário original.

### Síntese Física na FPGA Intel MAX 10 (`10M50DAF484C7G`, alvo `50,00 MHz`)

| Métrica | Monociclo (`monociclo/`) | Pipeline s/ Hazards (`pipeline_sem_hazard/`) | Pipeline c/ Hazards (`src/`) |
| :--- | :---: | :---: | :---: |
| **Logic Elements (LEs)** | `13.093 / 49.760` (`26%`) | `12.190 / 49.760` (`24%`) | `12.424 / 49.760` (`25%`) |
| **LUTs Combinacionais** | `7.926` (`16%`) | `8.020` (`16%`) | `8.312` (`17%`) |
| **Registradores Dedicados** | `9.217` (`19%`) | `9.611` (`19%`) | `9.614` (`19%`) |
| **$F_{\max}$ (Slow 1200mV 85C)** | `45,31 MHz` (`22,07 ns`) | `64,34 MHz` (`15,54 ns`) | **58,25 MHz** (`17,17 ns`) |
| **Setup Slack (`clk` @ 50 MHz)** | `-2,070 ns` *(não fecha)* | `+4,457 ns` *(cumpre)* | **+2,833 ns** *(cumpre)* |

> **Nota:** *Pipeline s/ Hazards* refere-se ao pipeline **sem controle de hazards** em hardware (`pipeline_sem_hazard/`); *Pipeline c/ Hazards* refere-se ao pipeline **com controle de hazards** em hardware (`src/`).

### Hardware vs. Software no `sort.bin` (até ordenação da RAM)

| Arquitetura / Firmware | Status | Instr. (`nop`s) | Ciclos | CPI | Tempo Real ($F_{\max}$) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Pipeline s/ Hazards** — Original (`sort.bin`) | **FAIL** | `49` (`8`) | *timeout* | — | Corrompe dados / fluxo |
| **Pipeline s/ Hazards** — Bolhas (`sort_nops.bin`) | PASS | `97` (`56`) | `392` | `2,53` | `6.092,6 ns` (`1,82×` mais lento) |
| **Pipeline s/ Hazards** — Reordenado (`sort_reordenado.bin`) | PASS | `84` (`43`) | `361` | `2,33` | `5.610,8 ns` (`1,68×` mais lento) |
| **Monociclo** (`sort.bin`) | PASS | `49` (`8`) | `155` | `1,00` | `3.420,8 ns` |
| **Pipeline c/ Hazards** (`sort.bin`) | **PASS** | `49` (`8`) | **195** | **1,26** | **3.348,2 ns** *(melhor tempo)* |

### Benchmark Multi-Firmware (`make benchmark`)

| Firmware (`assembly-mips/`) | Mono (ciclos / tempo) | Pipeline (ciclos / tempo) | CPI / IPC | Speedup ($F_{\max}$) | Desperdício (`stalls` + `flushes`) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `sort.bin` *(RAM ordenada)* | `155` / `3.420,8 ns` | `195` / `3.348,2 ns` | `1,26` / `0,79` | **1,022×** | `39` slots (`20,0%`) |
| `sort.bin` *(fim `jr $ra -> 0`)* | `187` / `4.127,1 ns` | `238` / `4.086,5 ns` | `1,27` / `0,79` | **1,010×** | `51` slots (`21,4%`) |
| `teste_isa.bin` *(16 instr.)* | `40` / `882,8 ns` | `50` / `858,5 ns` | `1,25` / `0,80` | **1,028×** | `9` slots (`18,0%`) |
| `teste_hazards.bin` *(`fib(7)`)* | `495` / `10.924,6 ns` | `721` / `12.379,6 ns` | `1,46` / `0,69` | `0,882×` | `225` slots (`31,2%`) |

---

## 6. Firmwares, Testbenches e Verificação Formal (`assembly-mips/`, `tb/`, `formal_test/`)

- **Firmwares ([`assembly-mips/`](assembly-mips/)):**
  - [`sort.s`](assembly-mips/sort.s) / `sort.bin`: *Bubble Sort* oficial (`sort` + `swap`).
  - [`teste_isa.s`](assembly-mips/teste_isa.s) / `teste_isa.bin`: exercício sistemático das 16 instruções.
  - [`teste_hazards.s`](assembly-mips/teste_hazards.s) / `teste_hazards.bin`: forwarding duplo, proteção de `$zero`, *Load-Use*, `lw -> sw`, *flushes*, `jal -> jr $ra` imediato e recursão dupla (`fib(7) = 13`).
  - [`assembly-mips/mars/`](assembly-mips/mars/): espelhos com `syscall` para validação no MARS 4.5.
- **Testbenches ([`tb/`](tb/)):** `14` bancadas em `make test` (`tb_alu.v`, `tb_datapath_aux.v`, `tb_reg_file.v`, `tb_control_unit.v`, `tb_instr_mem.v`, `tb_data_mem.v`, `tb_pipe_if_id.v`, `tb_pipe_id_ex.v`, `tb_pipe_ex_mem.v`, `tb_pipe_mem_wb.v`, `tb_forwarding_unit.v`, `tb_hazard_detection_unit.v`, `tb_mips_pipeline_top.v`, `tb_pipeline_isa_hazards.v`) + [`tb_benchmark_comparativo.v`](tb/tb_benchmark_comparativo.v).
- **Verificação Formal SVA ([`formal_test/`](formal_test/)):**
  - [`formal_forwarding_unit.sv`](formal_test/formal_forwarding_unit.sv): prova 5 propriedades (proteção de `$zero`, prioridade `EX/MEM > MEM/WB`, dependência estrita de `reg_write`, exclusão mútua e ausência de `2'b11`).
  - [`formal_top_control.sv`](formal_test/formal_top_control.sv): prova 5 invariantes (`!(mem_read && mem_write)`, exclusão entre *branch* e *jump*, contratos de `jal`, `sw` e `lw`).

---

## 7. Camada FPGA DE10-Lite e Simulador Visual (`fpga/`, `simulacao/`)

![Arquitetura do SoC MIPS Pipeline embarcado na Terasic DE10-Lite](docs/diagramas/arquitetura_soc_de10_lite.svg)

- **MMIO e LFSR ([`fpga/mips_pipeline_soc.v`](fpga/mips_pipeline_soc.v), [`fpga/lfsr_vec_gen.v`](fpga/lfsr_vec_gen.v)):** o firmware [`sort_fpga_soc.s`](fpga/sort_fpga_soc.s) lê os 6 dígitos de entrada nos endereços `0x3E0..0x3F4` (`992..1012($zero)`), ordena na RAM e estaciona em `halt: j halt`. Quando `SW[3] = 1`, `lfsr_vec_gen` (`SEED = 32'hACE1_BEEF`, polinômio `31^21^1^0`) sorteia 6 dígitos `0..9`; caso contrário usa `9 5 8 2 7 1` (`431` ciclos BCD).
- **Controles e Telemetria ([`fpga/de10_lite_top.v`](fpga/de10_lite_top.v)):**
  - `SW[0]` (Run/Pause), `SW[2:1]` (`00` passo em `KEY[1]`, `01` `~2,98 Hz`, `10` `~23,84 Hz`, `11` `25 MHz`), `SW[3]` (padrão/LFSR), `SW[9]` (vetor/`HEX` vs. contador BCD), `KEY[0]` (reset + novo sorteio).
  - `DP` acende por `4` ciclos no dígito gravado durante o `swap`; `LEDR[9:0]` expõem `done` (`9`), `dmem_we` (`8`), `stall` (`7`), `flush` (`6`), `run` (`5`) e `pc[6:2]` (`4:0`).
  - **Síntese física:** `71/71` pinos oficiais, `13.083` LEs (`26%`), `9.920` regs (`20%`), `40,72 MHz` em `cpu_clk` / `136,80 MHz` em `MAX10_CLK1_50`, `TNS = 0,000 ns`.
- **Simulador Visual ([`simulacao/`](simulacao/)):** [`tb_de10_lite_sim.v`](simulacao/tb_de10_lite_sim.v) instancia exatamente `de10_lite_top.v` com `SIM_MODE=1`, gera `trace_raw.csv`, e [`gerar_trace_web.py`](simulacao/gerar_trace_web.py) alimenta [`simulador_de10_lite.html`](simulacao/simulador_de10_lite.html) e [`simular_terminal.py`](simulacao/simular_terminal.py).

---

## 8. Sistema de Build, Makefiles e Scripts (`Makefile`, `scripts/`, `quartus/`)

- **[`Makefile`](Makefile) (raiz):** fachada unificada para simulação (`test`, `test-all`, `pipeline_top`, `pipeline_isa_hazards`, `benchmark`, `waves`), FPGA (`fpga-test`, `fpga-build`, `fpga-pgm`), simulador (`sim-web`) e Quartus (`quartus`, `quartus-build`, `quartus-metrics`).
- **Sub-Makefiles especializados:** [`tb/Makefile`](tb/Makefile), [`fpga/Makefile`](fpga/Makefile), [`simulacao/Makefile`](simulacao/Makefile), [`monociclo/Makefile`](monociclo/Makefile), [`pipeline_sem_hazard/Makefile`](pipeline_sem_hazard/Makefile) e [`docs/Makefile`](docs/Makefile).
- **Limpeza ([`scripts/clean.sh`](scripts/clean.sh)):** `make clean` remove apenas `.vvp`/`.vcd` preservando sínteses Quartus; `make distclean` limpa `build/` e artefatos gerados do Quartus (preservando `.qpf`, `.qsf` e `.sdc`).
