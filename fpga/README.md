# Embarque Físico na Terasic DE10-Lite (`fpga/`)

Esta camada implementa o **SoC completo e o wrapper físico de produção** para executar o *Bubble Sort* de 6 dígitos (`0..9`) ao vivo na placa **Terasic DE10-Lite (Intel MAX 10 `10M50DAF484C7G`)**, reutilizando integralmente os **19 módulos Golden RTL de [`../src/`](../src/)** sem modificá-los.

> **Arquitetura estritamente aditiva:** todos os módulos de `src/`, `tb/`, `assembly-mips/` e `quartus/mips_pipeline.*` permanecem intocados.

---

## Uso Rápido (`fpga/Makefile`)

Você pode executar da raiz do repositório via atalhos (`make fpga-test`, `make fpga-build`, `make fpga-pgm`) ou diretamente via `make -C fpga <alvo>`:

| Comando | O que faz |
| :--- | :--- |
| `make firmware` | Gera `sort_fpga_soc.s` e `sort_fpga_soc.bin` (57 instruções, MMIO) |
| `make test-soc` | Executa `tb_mips_pipeline_soc` (LFSR + MMIO, 4 rodadas) |
| `make test-top` | Executa `tb_de10_lite_top` (wrapper completo DE10-Lite, 5 cenários) |
| `make test` | Executa toda a suíte RTL da camada FPGA (`test-soc` + `test-top`) |
| `make waves-soc` | Abre `tb_mips_pipeline_soc.vcd` no GTKWave |
| `make waves-top` | Abre `tb_de10_lite_top.vcd` no GTKWave |
| `make map` | Análise e Elaboração rápida no Quartus (`mips_de10_lite`) |
| `make build` | Síntese completa no Quartus (`map -> fit -> asm -> sta`) e gera `.sof` |
| `make sta` | Executa apenas o Timing Analyzer (`quartus_sta`) |
| `make pgm` | Grava `fpga/quartus/output_files/mips_de10_lite.sof` via USB-Blaster |
| `make clean` | Remove `.vvp` e `.vcd` locais em `fpga/` |

---

## Controles Físicos na DE10-Lite (`de10_lite_top.v`)

| Interface | Função na Placa |
| :--- | :--- |
| **`KEY[0]`** | Reset síncrono ativo-baixo (possui *Power-On Reset* automático no boot; não exige pressionar `KEY[0]` ao ligar) |
| **`KEY[1]`** | Pulso de passo único do clock da CPU quando `SW[2:1] = 2'b00` |
| **`SW[0]`** | `0` = Pause (exibe *preview* do vetor inicial nos displays), `1` = Run |
| **`SW[2:1]`** | Seleção de clock: `00` passo (`KEY[1]`), `01` ~2,98 Hz, `10` ~23,84 Hz, `11` 25 MHz |
| **`SW[3]`** | Origem do vetor: `0` = padrão `[9, 5, 8, 2, 7, 1]`, `1` = sorteio LFSR 32 bits (6 dígitos `0..9`) |
| **`SW[9]`** | Modo dos displays `HEX5..HEX0`: `0` = vetor com `DP` aceso por 4 ciclos nas trocas; `1` = contador BCD de 6 dígitos de ciclos (sem zeros à esquerda) |
| **`LEDR[9:0]`** | `LEDR[9]`=`done`, `LEDR[8]`=`dmem_we`, `LEDR[7]`=`stall_active`, `LEDR[6]`=`flush_active`, `LEDR[5]`=`run_en & ~done`, `LEDR[4:0]`=`pc[6:2]` |

---

## Mapa MMIO e Firmware (`sort_fpga_soc.bin`)

* **Endereços MMIO (estágio `MEM` em `mips_pipeline_soc.v`):** `0x000003E0` a `0x000003F4` mapeiam as leituras de `v[0]..v[5]` para o vetor selecionado (`DEFAULT_VEC` ou `lfsr_vec_gen`), mantendo escritas normais na RAM para ordenação e espelhamento em `HEX5..HEX0`.
* **Firmware:** `sort_fpga_soc.bin` possui **57 instruções** (`HALT_WORD = 15`, `SORT_WORD = 16`, 12/16 instruções da ISA, `0` `nop`s), validado bit a bit contra os espelhos em `fpga/mars/`.

---

## Síntese Quartus Prime 19.1 (`fpga/quartus/mips_de10_lite.*`)

Resultados auditados para **Intel MAX 10 (`10M50DAF484C7G`)**:
* **Pinagem:** `71 / 71` pinos oficiais da DE10-Lite validados no `.pin` (`0` divergências, `IO_STANDARD` explícito em todas as portas).
* **Área e Registradores:** `13.083 / 49.760` Logic Elements (`26%`), `9.920` registradores dedicados (`20%`), `0` latches reais.
* **Temporização (Slow 1200mV 85C):** $F_{\max}$ = **`40,72 MHz`** (`cpu_clk` @ 25 MHz) / **`136,8 MHz`** (`MAX10_CLK1_50` @ 50 MHz), **`TNS = 0,000 ns`** nos 3 *corners*.
* **Bitstream gerado:** `fpga/quartus/output_files/mips_de10_lite.sof` (`3,22 MB`).

---

## Arquivos em `fpga/`

* `lfsr_vec_gen.v` — Gerador pseudoaleatório LFSR maximal de 32 bits (`SEED = 32'hACE1_BEEF`, proteção anti-lockup, dígitos `0..9` sem divisão).
* `mips_pipeline_soc.v` — SoC instanciando os 19 módulos de `src/` + multiplexador MMIO + sinais `stall_active` e `flush_active`.
* `seven_seg_decoder.v` — Decodificador parametrizado ativo-baixo de 7 segmentos + `dp` (`0..F`, `dp_on`, `blank`).
* `de10_lite_top.v` — Wrapper físico de 71 portas com sincronizadores 2-FF, *debouncers* (~20 ms), *Power-On Reset*, divisor de clock registrado e contador BCD sem divisão/módulo.
* `montar_sort_fpga_soc.py` — Montador bare-metal em Python 3.7+ (apenas biblioteca padrão).
* `tb_mips_pipeline_soc.v` / `tb_de10_lite_top.v` — Testbenches RTL completos (`4/4` + `5/5` cenários aprovados).
* `mars/` — Espelhos em Assembly MARS 4.5 para conferência visual.
