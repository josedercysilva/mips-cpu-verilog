# AGENTS.md — Guia Operacional para Agentes de IA

> **Projeto:** Processador MIPS 32 bits com Pipeline de 5 Estágios (Entrega 04 / Entrega Final — UFAM / FEEC)  
> **Mantenedor:** José Dercy Vieira da Silva Filho ([@josedercysilva](https://github.com/josedercysilva))  
> **Regras completas:** Consulte [`.gemini/rules.md`](.gemini/rules.md) (espelhado em `GEMINI.md`).

---

## 1. Leitura Obrigatória Inicial
Antes de alterar código ou propor mudanças, leia:
1. `contexto/MANUAL-GEMINI.md` — visão geral do estado real do projeto (hardware/testes/Quartus prontos) e foco da Entrega Final.
2. `contexto/quarta-entrega-arquivo-original-classroom.md` — enunciado e rubrica oficiais da Entrega 04 / Final (**prazo: 11/12/2026 até 13:59h**, **100 pontos**, vídeo/apresentação de **~15 min**).
3. `ARCHITECTURE.md` — guia técnico completo do código-fonte (5 estágios, hazards, comparativos, FPGA e build).
4. `contexto/arquitetura-pipeline-mips.md` — referência resumida da arquitetura implementada em `src/`.
5. `contexto/projeto-arquitetura-integra.md` — especificação C do benchmark *Bubble Sort* (**não modificar**).

---

## 2. Comandos Essenciais
```bash
make test                  # Executa todas as 14 bancadas no Icarus Verilog
make test-all              # Regressão completa (14/14 núcleo + suíte FPGA)
make pipeline_top          # Simula o Top-Level executando assembly-mips/sort.bin
make pipeline_isa_hazards  # Executa a suíte integrada teste_isa.bin + teste_hazards.bin
make benchmark             # Compara Monociclo vs. Pipeline e gera métricas
make waves                 # Abre build/pipeline_top.vcd no GTKWave
make fpga-test             # Executa os testbenches da camada FPGA (SoC + wrapper)
make fpga-build            # Síntese completa Quartus com os 71 pinos (mips_de10_lite)
make fpga-pgm              # Grava mips_de10_lite.sof na placa DE10-Lite
make sim-web               # Abre o simulador visual da DE10-Lite no navegador
make quartus-metrics       # Gera métricas comparativas de síntese (Quartus)
make clean                 # Limpa .vvp/.vcd (preserva síntese Quartus e métricas)
make distclean             # Limpeza total (inclui build/, relatórios e bitstreams do Quartus)
make -C tb <modulo>        # Executa testbench unitário individual (ex.: alu, reg_file)
make -C monociclo run      # Executa o baseline Monociclo da Entrega 02
make -C pipeline_sem_hazard run          # Simula o pipeline sem hazards (original, NOPs e reordenado)
make -C pipeline_sem_hazard metrics-tb   # Gera métricas de ciclos em pipeline_sem_hazard/metricas_tb.md
make -C pipeline_sem_hazard metrics-quartus # Gera métricas de síntese em pipeline_sem_hazard/metricas_quartus.md
make -C docs relatorio     # Compila o relatório IEEE via Tectonic
make -C docs apresentacao  # Compila os slides Beamer via Tectonic
```

---

## 3. Restrições Inegociáveis
* **Rubrica 3 (Parametrização):** Todo módulo em `src/` deve usar `parameter` para larguras de barramento e profundidades.
* **Rubrica 2 (Testbenches):** Todo componente deve possuir testbench em `tb/` com geração de `.vcd` para validação no GTKWave.
* **Escopo da ISA:** O processador suporta exatamente **16 instruções** (`add`, `sub`, `and`, `or`, `slt`, `nor`, `sll`, `jr`, `lw`, `sw`, `addi`, `slti`, `beq`, `bne`, `j`, `jal`). **Não** inventar ou adicionar instruções extras sem pedido explícito.
* **Política de Git em 3 Níveis:**
  * **Nível 1 (Permitido — leitura):** `status`, `diff`, `log`, `show`, `branch` *(apenas listagem)*, `tag -l`, `remote -v`, `show-ref`, `ls-tree`, `merge-base`, `rev-parse`, `check-ignore` e `-h`/`--help`.
  * **Nível 2 (Permitido — testes sem mutação):** *dry-runs* somente-leitura (`merge-base --is-ancestor`, `merge-tree --write-tree`, `apply --check`) ou testes descartáveis fora do repositório (`/tmp/`), **nunca** alterando o repositório real.
  * **Nível 3 (Proibido sem autorização expressa — qualquer mutação):** `add`, `commit`, `checkout`, `switch`, `branch` *(criar/apagar/renomear)*, `merge`, `rebase`, `cherry-pick`, `reset`, `restore`, `revert`, `stash`, `clean`, `tag` *(criar/apagar/forçar)*, `rm`, `mv`, `push`, `pull`, `fetch`, `remote` *(modificar)*.
  * Ao sugerir comandos de `commit`/`merge`/`tag` ao usuário, conferir antes o estado real via Nível 1 e usar sempre `-m '...'` (aspas simples, sem heredoc `<<'EOF'`).
* **Git limpo e branch protection:** Nunca dar push direto em `main`; não versionar `.vcd`, `.vvp`, `build/`, `quartus/db/`, `quartus/output_files/`, `fpga/quartus/db/`, `fpga/quartus/output_files/`, `fpga/quartus/fpga/` ou `*.sof`.
* **Preservar arquivos originais:** Não modificar `contexto/projeto-arquitetura-integra.md` nem `contexto/quarta-entrega-arquivo-original-classroom.md`.
