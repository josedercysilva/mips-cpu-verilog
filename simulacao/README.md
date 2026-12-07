# Simulação ao Vivo da Terasic DE10-Lite (`simulacao/`)

Este diretório simula **fielmente ao RTL real** (`src/mips_pipeline_top.v`) como os **6 displays de 7 segmentos (`HEX5..HEX0`)** e os **10 LEDs (`LEDR[9:0]`)** da placa Terasic DE10-Lite se comportam ao vivo durante a ordenação de 6 dígitos (`0..9`) via *Bubble Sort* sem `nop`s.

> **Sem dependências externas / sem `.venv`:** todos os scripts Python utilizam apenas a biblioteca padrão do Python 3 (`json`, `csv`, `pathlib`, `argparse`, `time`, `sys`), junto com `iverilog`/`vvp` e `gtkwave`.

---

## Uso Rápido via `Makefile`

Você pode executar diretamente da raiz do projeto com `make -C simulacao <alvo>` ou entrar na pasta (`cd simulacao`) e rodar `make <alvo>`:

| Comando | O que faz |
| :--- | :--- |
| `make` (ou `make run`) | Compila e simula o vetor padrão `[9, 5, 8, 2, 7, 1]` e gera os traces |
| `make run VEC="9 8 6 4 2 0"` | Simula qualquer vetor customizado de 6 dígitos (`0..9`) |
| `make preset-padrao` | Simula o vetor padrão `[9, 5, 8, 2, 7, 1]` |
| `make preset-pior` | Simula o pior caso invertido `[9, 8, 6, 4, 2, 0]` (`15` swaps) |
| `make preset-melhor` | Simula o melhor caso já ordenado `[1, 2, 3, 5, 7, 9]` (`0` swaps) |
| `make preset-repetidos` | Simula vetor com valores repetidos `[5, 2, 8, 2, 1, 5]` |
| `make web` | Abre `simulador_de10_lite.html` no navegador (gera o trace se faltar) |
| `make terminal [FPS=12]` | Exibe animação ao vivo dos displays `HEX5..HEX0` e `LEDR` no terminal |
| `make step` | Avança a animação ciclo a ciclo no terminal pressionando `Enter` |
| `make summary` | Imprime a tabela-resumo de todas as trocas do vetor |
| `make waves` | Abre `de10_lite_sim.vcd` no GTKWave |
| `make clean` | Remove os artefatos gerados, deixando apenas os arquivos-fonte |

---

## Arquivos-Fonte vs. Artefatos Gerados

### Arquivos-fonte (prontos para versionamento)
* `Makefile` — Orquestração direta de simulação, presets, visualização e limpeza.
* `.gitignore` — Ignora artefatos gerados localmente (`make clean`) sem poluir o repositório.
* `rodar_simulacao.sh` — Pipeline completo: monta firmware $\to$ `iverilog` $\to$ `vvp` $\to$ `gerar_trace_web.py`.
* `montar_sort_fpga.py` — Gera `sort_fpga.s`, `sort_fpga.bin` e `disasm_map.json` (16 instruções da ISA, sem `nop`s).
* `seven_seg_decoder.v` — Decodificador parametrizado de 7 segmentos + `dp` ativo-baixo da DE10-Lite.
* `de10_lite_top.v` — Wrapper parametrizado da placa instanciando `mips_pipeline_top`.
* `tb_de10_lite_sim.v` — Testbench que executa o RTL real, valida ordenação/displays/`LEDR[9]` e grava `trace_raw.csv` e `de10_lite_sim.vcd`.
* `gerar_trace_web.py` — Converte `trace_raw.csv` em `trace_fpga.json` e `trace_data.js`.
* `simulador_de10_lite.html` — Painel visual interativo da DE10-Lite (carrega `trace_data.js`).
* `simular_terminal.py` — Visualizador/animador em texto para terminal.

### Artefatos gerados (removidos por `make clean`)
`de10_lite_sim.vvp`, `de10_lite_sim.vcd`, `trace_raw.csv`, `trace_fpga.json`, `trace_data.js`, `disasm_map.json`, `sort_fpga.s`, `sort_fpga.bin`.
