# Diretrizes e Regras do Projeto MIPS com Pipeline (Entrega 04 — Entrega Final)

> **Autor das Regras e Mantenedor do Repositório (GitHub):** José Dercy Silva ([@josedercysilva](https://github.com/josedercysilva))

Este documento define o contexto operacional, convenções arquiteturais e restrições obrigatórias para o assistente **Antigravity** neste repositório.

---

## 1. Identificação do Projeto e Equipe
- **Disciplina:** Arquitetura de Sistemas Digitais e Laboratório (UFAM)
- **Professor:** Thiago Brito Bezerra
- **Autor das regras e Mantenedor:** José Dercy Vieira da Silva Filho ([@josedercysilva](https://github.com/josedercysilva))
- **Equipe do Projeto:** José Dercy Vieira da Silva Filho e Vinicius Menezes.
- **Plataforma Alvo:** FPGA Intel MAX 10 / Altera DE10-Lite (10M50DAF484C7G)
- **Software de Síntese:** Intel Quartus Prime
- **Simulação RTL:** Icarus Verilog (`iverilog`) e GTKWave (`scripts/run_simulation.sh`, `scripts/run_all_tests.sh`)
- **Prazo da Entrega Final (Quarta Avaliação):** 11/12/2026, até às 13:59h (Pontuação Total: 100 pontos)
- **Onboarding de Contexto:** Leia `ARCHITECTURE.md`, `contexto/MANUAL-GEMINI.md`, `contexto/quarta-entrega-arquivo-original-classroom.md`, `contexto/arquitetura-pipeline-mips.md` e `contexto/projeto-arquitetura-integra.md` antes de iniciar alterações.

---

## 2. Regras Mandatórias de Hardware (Verilog HDL)
1. **Parametrização Obrigatória (Boas Práticas / Rubrica 1 e 3):**
   - Todo módulo deve obrigatoriamente declarar parâmetros para barramentos e dimensões (ex.: `parameter DATA_WIDTH = 32`, `ADDR_WIDTH = 32`). Módulos sem parametrização violam a rubrica de boas práticas e serão rejeitados.
2. **Modularização por Bibliotecas:**
   - **Caminho de Dados:** `src/datapath/` (ALU, Register File, Somadores, Multiplexadores parametrizados 2:1, 3:1, 4:1, Extensores de Sinal, Program Counter).
   - **Registradores de Pipeline:** `src/pipeline/` (`pipe_if_id.v`, `pipe_id_ex.v`, `pipe_ex_mem.v`, `pipe_mem_wb.v`) com sinais de habilitação (`enable` para stall) e reinicialização síncrona/assíncrona (`flush`/`rst`).
   - **Unidades de Resolução de Riscos (Hazards):** `src/hazard/` (`forwarding_unit.v` para adiantamentos de dados RAW; `hazard_detection_unit.v` para detecção de perigo Load-Use com geração de stalls/bolhas).
   - **Unidade de Controle:** `src/control/` (`main_control.v`, `alu_control.v` e `control_unit.v`).
   - **Memória:** `src/memory/` (Memória de Instruções ROM `instr_mem.v` e Memória de Dados RAM `data_mem.v`).
   - **Top-Level:** `src/mips_pipeline_top.v` integrando os 5 estágios (IF, ID, EX, MEM, WB).
   - **Baseline Legado e Estudo Comparativo:** `monociclo/` (MIPS Monociclo da Entrega 02) e `pipeline_sem_hazard/` (pipeline sem controle de hazards) isolados para comparação de desempenho.
   - **Camada FPGA e Simulador:** `fpga/` (SoC MMIO, LFSR e wrapper DE10-Lite de 71 pinos) e `simulacao/` (simulador visual web/terminal).
3. **Tratamento Rigoroso de Perigos (Hazards):**
   - **Riscos de Dados (RAW):** Resolvidos via *Forwarding Unit*, encaminhando resultados dos estágios EX/MEM e MEM/WB diretamente para as entradas da ULA sem paradas desnecessárias de pipeline.
   - **Risco Load-Use:** Resolvido pela *Hazard Detection Unit*, inserindo 1 ciclo de bolha (stall em `PC` e `IF/ID`, e zeramento dos sinais de controle em `ID/EX`).
   - **Riscos de Controle (Branches e Jumps):** Descarte correto de instruções especulativas através de pulsos de `flush` nos registradores de pipeline.
4. **Instruções Suportadas pelo Caminho de Dados (16 Instruções):**
   - Tipo R: `add`, `sub`, `and`, `or`, `slt`, `nor`, `sll`, `jr`.
   - Tipo I: `lw`, `sw`, `addi`, `slti`, `beq`, `bne`.
   - Tipo J: `j`, `jal`.
   *(Não adicionar instruções fora dessa lista sem solicitação explícita do usuário; o benchmark oficial da disciplina usa apenas esse conjunto.)*
5. **Testbenches Individuais e Top-Level (Rubrica 1 e 4 — Testes de todos os blocos):**
   - Todo componente deve ter seu testbench unitário em `tb/` (ex.: `tb_pipe_if_id.v`, `tb_forwarding_unit.v`, `tb_hazard_detection_unit.v`, `tb_mips_pipeline_top.v`).
   - Todos os testes devem compilar e executar via Icarus Verilog gerando formas de onda `.vcd` para validação no GTKWave.

---

## 3. Convenção de Registradores do Benchmark (Bubble Sort)
Para conformidade estrita com o roteiro da disciplina e o código C/Assembly oficial:
- `$a0` (`$4`): Endereço base do vetor `v`
- `$a1` (`$5`): Tamanho `n` ou argumento `k`
- `$s0` (`$16`): Variável `i` do laço externo
- `$s1` (`$17`): Variável `j` do laço interno
- `$sp` (`$29`): Ponteiro de pilha
- `$ra` (`$31`): Endereço de retorno de procedimento (`swap`)

---

## 4. Padrões do Relatório Técnico (LaTeX)
- Local: `docs/relatorio/`
- Arquivo principal: `relatorio_entrega_final.tex` (compilado via `make -C docs relatorio` / `./compilar.sh`)
- Compilador padrão: **Tectonic** (`tectonic relatorio_entrega_final.tex` ou `./compilar.sh`)
- Modelo obrigatório: **IEEE Conference (`IEEEtran`)**
- Conteúdo essencial (Rubrica 4): Descrição da arquitetura de 5 estágios e de **todos os blocos funcionais** do processador MIPS, **código parametrizado implementado**, detalhamento dos registradores entre estágios, resolução de perigos de dados (Forwarding e Load-Use) e **perigos de controle** (`flush` em desvios e saltos), **testes realizados para cada bloco funcional** (as 14 bancadas em `tb/`, verificação formal SVA e firmwares `sort.bin`, `teste_isa.bin`, `teste_hazards.bin`), formas de onda do GTKWave comprovando a ordenação do vetor via Bubble Sort, comparativo de desempenho (`make benchmark`) contra o processador monociclo da Entrega 02 e resultados reais de síntese física na FPGA Intel MAX 10 (`make quartus-metrics`).

---

## 5. Padrões da Apresentação em Vídeo (YouTube)
- **Duração:** Em torno de 15 minutos.
- **Plataforma:** YouTube (link listado ou público).
- **Conteúdo (Rubrica 5):** Apresentação alinhada às 5 rubricas da Entrega Final: integração e testes dos blocos funcionais, datapath completo com pipeline e resolução de perigos de dados e de controle, demonstração de programa executando no MIPS com análise das formas de onda no GTKWave, e comparativo de métricas de síntese/desempenho contra o Monociclo.

---

## 6. Fluxo de Trabalho, Versionamento e Git
- **Política de Git em 3 Níveis:**
  - **Nível 1 — Permitido (somente leitura / inspeção):** `git status`, `git diff`, `git log`, `git show`, `git branch` *(apenas listagem)*, `git tag -l`, `git remote -v`, `git show-ref`, `git ls-tree`, `git merge-base`, `git rev-parse`, `git check-ignore` e flags `-h`/`--help`.
  - **Nível 2 — Permitido para testes (sem mutação do repositório):** *dry-runs* somente-leitura (`git merge-base --is-ancestor`, `git merge-tree --write-tree`, `git apply --check`) ou testes descartáveis fora do repositório (ex.: em `/tmp/`), **nunca** alterando o estado do repositório real (`stash`, `checkout` ou branch temporária).
  - **Nível 3 — Estritamente proibido sem autorização expressa (qualquer mutação):** `add`, `commit`, `checkout`, `switch`, `branch` *(criar/apagar/renomear)*, `merge`, `rebase`, `cherry-pick`, `reset`, `restore`, `revert`, `stash`, `clean`, `tag` *(criar/apagar/forçar)*, `rm`, `mv`, `push`, `pull`, `fetch`, `remote` *(add/set-url/remove)*.
  - **Padrão de Comandos Sugeridos ao Usuário:** Sempre consultar o estado real via Nível 1 antes de sugerir comandos de `commit`, `merge` ou `tag`; usar sempre `-m '...'` com aspas simples (nunca heredoc `<<'EOF'`); e nunca incluir pastas ignoradas pelo `.gitignore` nem artefatos gerados (`.vcd`, `.vvp`, `build/`, `quartus/output_files/`, `fpga/quartus/output_files/`, `fpga/quartus/fpga/`, `*.sof`).
  - **Motivo:** o usuário utiliza o Git manualmente junto ao Antigravity como ferramenta principal para depurar, revisar diffs e manter controle total sobre todas as alterações no repositório.
- **Gestão do Repositório (José Dercy):**
  - **Branch Protection:** Proibido push direto na branch `main`. Todo desenvolvimento deve ocorrer em branches de funcionalidade e ser integrado via Pull Request (PR).
  - **Contratos de Interface (Skeletons):** O desenvolvimento de qualquer módulo inicia pela definição das portas (`input`, `output`) e parâmetros (`DATA_WIDTH`, etc.) antes da implementação da lógica interna.
  - **Critérios de Aceitação de PR (conforme `.github/PULL_REQUEST_TEMPLATE.md`):**
    1. **Contrato de Interface:** Portas e parâmetros rigorosamente mantidos.
    2. **Testbench Unitário:** Testbench atualizado ou criado na pasta `tb/`.
    3. **Simulação RTL:** Compilação e execução local sem erros via Icarus Verilog (`iverilog`).
    4. **Validação Visual:** Inspeção das formas de onda no GTKWave demonstrando integridade lógica e ausência de glitches ou corridas.
    5. **Commit Limpo:** Proibido versionar arquivos gerados (`.vcd`, `.out`, `.vvp`, arquivos temporários do Quartus).
  - **Aprovação Mandatória:** Nenhum PR pode sofrer merge sem revisão e aprovação explícita do mantenedor (@josedercysilva).
