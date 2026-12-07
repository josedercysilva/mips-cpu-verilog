# Simulação ao Vivo da Terasic DE10-Lite (`simulacao/`)

Este diretório simula **100% o mesmo RTL e firmware de produção gravados na placa física** ([`../fpga/de10_lite_top.v`](../fpga/de10_lite_top.v), [`../fpga/mips_pipeline_soc.v`](../fpga/mips_pipeline_soc.v), [`../fpga/lfsr_vec_gen.v`](../fpga/lfsr_vec_gen.v), [`../fpga/seven_seg_decoder.v`](../fpga/seven_seg_decoder.v), os **19 módulos Golden RTL** de [`../src/`](../src/) e [`../fpga/sort_fpga_soc.bin`](../fpga/sort_fpga_soc.bin)), reproduzindo ciclo a ciclo os **6 displays (`HEX5..HEX0`)**, os **10 LEDs (`LEDR[9:0]`)**, o **Power-On Reset (POR)** e o **contador BCD sem zeros à esquerda**.

> **Sem dependências externas / sem `.venv`:** todos os scripts Python utilizam apenas a biblioteca padrão do Python 3.7+ junto com `iverilog`/`vvp` e `gtkwave`.

---

## Uso Rápido via `Makefile`

Execute da raiz com `make -C simulacao <alvo>` (ou `make sim-web`) ou dentro de `simulacao/`:

| Comando | O que faz |
| :--- | :--- |
| `make` (ou `make run`) | Simula o vetor padrão `[9, 5, 8, 2, 7, 1]` (`431` ciclos BCD) e gera os traces |
| `make run VEC="9 8 6 4 2 0"` | Simula qualquer vetor customizado de 6 dígitos (`0..9`) no mesmo RTL da placa |
| `make preset-padrao` | Simula o vetor padrão `[9, 5, 8, 2, 7, 1]` (`SW[3]=0`) |
| `make preset-pior` | Simula o pior caso invertido `[9, 8, 6, 4, 2, 0]` (`15` swaps) |
| `make preset-melhor` | Simula o melhor caso já ordenado `[1, 2, 3, 5, 7, 9]` (`0` swaps) |
| `make preset-repetidos` | Simula vetor com repetidos `[5, 2, 8, 2, 1, 5]` |
| `make preset-lfsr` | Simula o modo aleatório real da placa com `SW[3]=1` (`lfsr_vec_gen`) |
| `make web` | Abre `simulador_de10_lite.html` no navegador (com velocidades físicas de `SW[2:1]`) |
| `make terminal [FPS=12]` | Exibe animação ao vivo dos displays `HEX5..HEX0` e `LEDR` no terminal |
| `make step` | Avança a animação ciclo a ciclo no terminal pressionando `Enter` |
| `make summary` | Imprime resumo das transições do vetor e contadores de hazards |
| `make waves` | Abre `de10_lite_sim.vcd` no GTKWave |
| `make clean` | Remove os artefatos gerados, mantendo apenas os fontes limpos |

---

## Arquivos-Fonte vs. Artefatos Gerados

### Arquivos-fonte (versionados)
* `Makefile` — Orquestração de presets (`VEC="..."`, `preset-lfsr`), web, terminal e limpeza.
* `.gitignore` — Ignora os artefatos locais gerados pelo simulador.
* `rodar_simulacao.sh` — Compila `src/` + `fpga/` + `tb_de10_lite_sim.v` via `iverilog -g2012 -Wall`, executa `vvp` e gera os traces.
* `tb_de10_lite_sim.v` — Testbench sobre o wrapper físico real (`fpga/de10_lite_top.v`), validando boot via POR, preview em Pause, `HEX5..HEX0`, `LEDR[9:0]` e contador BCD.
* `gerar_trace_web.py` — Lê `trace_raw.csv` e `../fpga/sort_fpga_soc.{s,bin}` para gerar `trace_fpga.json` e `trace_data.js`.
* `simulador_de10_lite.html` — Painel visual interativo da DE10-Lite (`SW[2:1]`, `SW[9]` com supressão de zeros à esquerda e `LEDR6=FLUSH`).
* `simular_terminal.py` — Visualizador/animador em texto para terminal.

### Artefatos gerados (removidos por `make clean`)
`de10_lite_sim.vvp`, `de10_lite_sim.vcd`, `trace_raw.csv`, `trace_fpga.json`, `trace_data.js`.
