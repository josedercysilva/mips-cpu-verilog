# Manual de Contexto Rápido para Novos Chats (Gemini / Antigravity)

Leia este guia antes de propor alterações, responder dúvidas ou editar código neste repositório.

---

## 1. O que é este projeto (Escopo da Entrega 04 — Entrega Final)
* **Disciplina:** FTL065 — Arquitetura de Sistemas Digitais e Laboratório (UFAM / FEEC) — Prof. Thiago Brito Bezerra.
* **Equipe:** José Dercy Vieira da Silva Filho ([@josedercysilva](https://github.com/josedercysilva)) e Vinicius Menezes.
* **Objetivo Atual (Quarta Avaliação Parcial / Entrega Final):** Consolidar a entrega final do **Processador MIPS 32 bits com Pipeline de 5 estágios** (`IF`, `ID`, `EX`, `MEM`, `WB`) em **Verilog HDL**, com todos os módulos parametrizados (`parameter`), testbenches individuais e top-level, síntese em FPGA **Intel MAX 10 / Terasic DE10-Lite (`10M50DAF484C7G`)**, focando na redação do **Relatório Técnico IEEE completo** (Rubrica 4) e na **Apresentação / Vídeo no YouTube de ~15 minutos** (Rubrica 5).
* **Prazo Oficial do Classroom:** **11/12/2026 até às 13:59h** (**100 pontos**; atenção: o cabeçalho do Google Classroom exibe `23:59`, mas o texto oficial determina `13:59h` com desconto de 2 pontos após o horário).
* **Documentos de Referência:**
  - `contexto/quarta-entrega-arquivo-original-classroom.md` *(enunciado e 5 rubricas da Entrega Final — não modificar)*.
  - `contexto/projeto-arquitetura-integra.md` *(especificação geral e código C do benchmark Bubble Sort — não modificar)*.
  - `contexto/arquitetura-pipeline-mips.md` *(resumo estrutural dos 5 estágios e das 16 instruções; nota: no RTL final em `src/mips_pipeline_top.v`, `if_id_flush = ex_branch_taken | ex_jr | id_jump_taken` e o estágio `EX/MEM` encaminha `mem_pc_plus_4` quando `mem_mem_to_reg == 2'b10` para `jal`)*.
  - `notas/livro_implementacao_mips_pipeline.md` *(referência técnica consolidada local com códigos, todos os 14 testbenches, métricas reais do Quartus, traces ciclo a ciclo e FAQ — ignorada pelo Git, ideal para consulta rápida ao redigir o relatório e os slides)*.

---

## 2. Estado Real do Repositório (O que já está pronto vs. O que falta)

1. **Hardware RTL (`src/`) — 100% Concluído e Integrado na `main` (Rubricas 1 e 3 atendidas):**
   - 20 módulos Verilog HDL parametrizados (`parameter`), `0` latches reais.
   - Top-Level `src/mips_pipeline_top.v` integrando `IF`, `ID`, `EX`, `MEM`, `WB`, os 4 registradores de barreira (`src/pipeline/`), `forwarding_unit.v` (`EX/MEM > MEM/WB`, proteção de `$zero` e forwarding de `PC+4` para `jal`), `hazard_detection_unit.v` (bolha de 1 ciclo em *Load-Use*), *write-through* interno `WB -> ID` e resolução completa de **perigos de controle** (`if_id_flush` em `beq`, `bne`, `jr`, `j`, `jal` e `id_ex_flush` em `beq`, `bne`, `jr` sem exigir `nop`s).
   - Escopo fechado de **16 instruções**: `add`, `sub`, `and`, `or`, `slt`, `nor`, `sll`, `jr`, `lw`, `sw`, `addi`, `slti`, `beq`, `bne`, `j`, `jal`.
   - **Não invente instruções extras** (`xor`, `andi`, `ori` não fazem parte da especificação).

2. **Testbenches, Verificação Formal e Benchmarks (`tb/`, `assembly-mips/`, `formal_test/`) — 100% Concluídos (Rubricas 1 e 2 atendidas):**
   - `make test`: **14/14 bancadas aprovadas** no Icarus Verilog (`iverilog -g2012 -Wall`, `0` warnings de compilação), todas gerando `.vcd` em `build/`, com layout GTKWave pronto em `scripts/pipeline_top.gtkw` (`make waves-pipeline`).
   - 3 firmwares *bare-metal* equivalentes entre MARS 4.5, Monociclo (`monociclo/`) e Pipeline: `sort.bin` (`[88, 15, 42, 7, 99]` → `[7, 15, 42, 88, 99]`), `teste_isa.bin` (16 instruções) e `teste_hazards.bin` (hazards sem `nop` + `fib(7) = 13`).
   - `make benchmark` (`tb/tb_benchmark_comparativo.v`): comparativo direto Monociclo vs. Pipeline (`sort.bin` ordena RAM em `195` ciclos / `3348,2 ns` no Pipeline vs. `155` ciclos / `3420,8 ns` no Monociclo, speedup `1,022x`; em `tb_mips_pipeline_top.v` totaliza `205` ciclos contando a folga final de estabilização, com `11` stalls e `9` flushes).
   - Verificação formal SVA provada via Yosys SAT solver em `formal_test/` (`formal_top_control.sv` e `formal_forwarding_unit.sv`).

3. **Síntese Física Intel Quartus Prime (`quartus/`, `monociclo/quartus/`) — 100% Concluída:**
   - FPGA Intel MAX 10 `10M50DAF484C7G` (DE10-Lite, restrição `.sdc` de `50 MHz` / `20,000 ns`) via `make quartus-metrics`:
     - **Pipeline:** `12.424 / 49.760` LEs (`25%`), `8.312` LUTs, `9.614` registradores dedicados, **$F_{\max} = 58{,}25\text{ MHz}$** (`17,17 ns`), Setup Slack **`+2,833 ns`** (fecha 50 MHz), `0` latches reais.
     - **Monociclo:** `13.093 / 49.760` LEs (`26%`), `7.926` LUTs, `9.217` registradores dedicados, **$F_{\max} = 45{,}31\text{ MHz}$** (`22,07 ns`), Setup Slack `-2,070 ns` (não fecha 50 MHz), `0` latches reais.
     - Ganho físico de frequência ($F_{\max}$): **`1,29x`**.

4. **Pendências para a Entrega Final (O que fazer agora):**
   - **Rubrica 4 — Relatório Técnico IEEE (`docs/relatorio/`):** Redigir o relatório final em `IEEEtran` + Tectonic (lá ainda consta apenas `relatorio_segunda_entrega.tex` da Entrega 02), cobrindo **todos os blocos funcionais**, **código implementado**, **testes realizados para cada bloco funcional**, resolução de hazards de dados e de controle, ondas do GTKWave e comparativo Monociclo vs. Pipeline (Quartus + `make benchmark`), atualizando `docs/relatorio/compilar.sh` e `docs/relatorio/README.md`.
   - **Rubrica 5 — Apresentação (~15 min) e Vídeo no YouTube (`docs/apresentacao/`):** Atualizar `docs/apresentacao/slides_apresentacao.tex` (atualmente da Entrega 02), compilar com `make apresentacao`, gravar a apresentação (~15 min) e registrar o link do YouTube no relatório e no `README.md`.
   - *(Opcional)* Se o professor solicitar demonstração física na placa DE10-Lite (além da simulação RTL + síntese Quartus), criar apenas um wrapper externo `de10_lite_top.v` mapeando LEDs/HEX/botões sem alterar `src/mips_pipeline_top.v`.

---

## 3. Mapa Rápido de Arquivos

```text
.
├── AGENTS.md / GEMINI.md        -> Regras obrigatórias de engenharia (AGENTS / .gemini/rules.md)
├── Makefile                     -> Alvos: test, pipeline_top, pipeline_isa_hazards, benchmark, waves-pipeline, quartus*, relatorio, apresentacao, clean
├── assembly-mips/               -> Firmwares bare-metal (sort.s/.bin, teste_isa.s/.bin, teste_hazards.s/.bin) e mars/
├── contexto/                    -> Especificação do Classroom (Entrega Final), arquitetura e este manual
├── docs/                        -> Relatório LaTeX (IEEEtran + Tectonic) e slides Beamer
├── formal_test/                 -> Verificação formal SVA (forwarding_unit e controle top-level)
├── monociclo/                   -> Baseline Monociclo da Entrega 02 (para comparação)
├── notas/                       -> Anotações locais consolidadas e captura PDF do Classroom (ignorado pelo Git)
├── quartus/                     -> Projeto Quartus MAX 10 (mips_pipeline.qpf / .qsf / .sdc)
├── scripts/                     -> run_simulation.sh, run_all_tests.sh, view_waves.sh, quartus_metrics.py, clean.sh, *.gtkw
├── src/                         -> Código Verilog HDL parametrizado (control, datapath, hazard, memory, pipeline)
└── tb/                          -> 15 bancadas de teste (14 de regressão + tb_benchmark_comparativo.v)
```

---

## 4. Comandos Mais Úteis

```bash
make test                  # Roda todas as 14 simulações no Icarus Verilog
make pipeline_top          # Simula o Top-Level do pipeline com sort.bin
make pipeline_isa_hazards  # Executa a suíte integrada teste_isa.bin + teste_hazards.bin
make benchmark             # Compara Monociclo vs. Pipeline e gera métricas
make waves-pipeline        # Abre build/pipeline_top.vcd com scripts/pipeline_top.gtkw
make -C monociclo run      # Roda o baseline Monociclo da Entrega 02
make clean                 # Remove build/, .vvp, .vcd e temporários do Quartus
make relatorio             # Compila relatório LaTeX via Tectonic
make apresentacao          # Compila slides Beamer via Tectonic
make quartus-metrics       # Gera métricas comparativas de síntese (Quartus)
```

---

## 5. Regras de Ouro ao Trabalhar Aqui

1. **Nunca dê push direto na branch `main`:** desenvolva em branches de funcionalidade e integre via PR após revisão de `@josedercysilva`.
2. **Mantenha todos os módulos parametrizados:** nunca remova ou deixe de usar `parameter` em módulos de `src/`.
3. **Respeite o escopo de instruções:** use apenas as **16 instruções** descritas em `contexto/arquitetura-pipeline-mips.md` (não adicione novas instruções sem pedido explícito do usuário).
4. **Não toque nos arquivos originais da disciplina:** preserve `contexto/quarta-entrega-arquivo-original-classroom.md` e `contexto/projeto-arquitetura-integra.md`.
5. **Não execute comandos `git` sem autorização expressa:** mesmo em autonomia total, não rode nenhum comando `git`; o usuário utiliza Git + Antigravity manualmente para depurar e revisar todas as mudanças. Além disso, mantenha o repositório limpo (sem `.vcd`, `.vvp`, `build/` ou temporários do Quartus).
6. **Sempre valide após editar Verilog:** rode `make test` (ou `./scripts/run_simulation.sh <alvo>`) e reporte apenas o que realmente foi executado e observado.
