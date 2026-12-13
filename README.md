# Processador MIPS 32 bits com Pipeline de 5 Estágios

Implementação em **Verilog HDL (IEEE 1364-2005)** de um processador **MIPS de 32 bits** com pipeline clássico de 5 estágios (`IF`, `ID`, `EX`, `MEM`, `WB`), módulos parametrizados, 16 instruções da ISA, resolução completa de perigos (*Forwarding* para conflitos RAW, *Hazard Detection* para *Load-Use*, *Flush* síncrono para desvios/saltos e *bypass* `WB -> ID`) e prototipação física em FPGA.

> **Disciplina:** FTL065 — Arquitetura de Sistemas Digitais e Laboratório (UFAM / FEEC)  
> **Equipe:** José Dercy Vieira da Silva Filho ([@josedercysilva](https://github.com/josedercysilva)) e Vinicius Menezes  
> **Plataforma Alvo:** FPGA Intel MAX 10 (`10M50DAF484C7G`) — Placa Terasic DE10-Lite

---

## Resumo de Resultados (FPGA MAX 10 + `sort.bin`)

Síntese no Intel Quartus Prime 19.1 (`10M50DAF484C7G`, alvo `50,00 MHz`, *Slow 1200mV 85C*) e execução do benchmark oficial *Bubble Sort* até a ordenação da RAM:

| Arquitetura | Logic Elements | $F_{\max}$ (Slow) | Ciclos (`sort.bin`) | Tempo Real ($F_{\max}$) |
| :--- | :---: | :---: | :---: | :---: |
| **Monociclo** ([`monociclo/`](monociclo/)) | `13.093` (`26%`) | `45,31 MHz` | `155` | `3.420,8 ns` |
| **Pipeline s/ Hazards** ([`pipeline_sem_hazard/`](pipeline_sem_hazard/)) | `12.190` (`24%`) | `64,34 MHz` | `361` *(reordenado)* | `5.610,8 ns` |
| **Pipeline c/ Hazards** ([`src/`](src/)) | `12.424` (`25%`) | **58,25 MHz** | **195** | **3.348,2 ns** |

> **Nota:** *Pipeline s/ Hazards* refere-se ao pipeline **sem controle de hazards** em hardware (`pipeline_sem_hazard/`); *Pipeline c/ Hazards* refere-se ao pipeline **com controle de hazards** em hardware (`src/`).

* **Validação RTL e ISA:** `14/14` bancadas unitárias/integração do núcleo + suíte FPGA aprovadas via `make test-all`, cobrindo `sort.bin`, `teste_isa.bin` (todas as 16 instruções) e `teste_hazards.bin` (`fib(7)`).
* **Prototipação na DE10-Lite (`fpga/`):** SoC com MMIO, LFSR de 32 bits, *Power-On Reset*, *debouncers* e telemetria em `HEX5..HEX0` e `LEDR[9:0]` (`71/71` pinos oficiais, `13.083` LEs / `26%`, **40,72 MHz** em `cpu_clk`, `TNS = 0,000 ns`), validado em placa ordenando `9 5 8 2 7 1` → `1 2 5 7 8 9` com `LEDR9` aceso.

---

## Estrutura do Repositório

```text
.
├── src/                    # RTL parametrizado do MIPS Pipeline (datapath, control, hazard, memory, pipeline)
├── tb/                     # 14 testbenches de regressão + benchmark comparativo (Icarus Verilog)
├── assembly-mips/          # Firmwares bare-metal (.s/.bin) e espelhos MARS 4.5
├── fpga/                   # SoC MMIO, LFSR, wrapper de 71 pinos e projeto Quartus da DE10-Lite
├── simulacao/              # Simulador visual web/terminal e RTL da DE10-Lite
├── monociclo/              # Baseline MIPS Monociclo isolado (Entrega 02)
├── pipeline_sem_hazard/    # Estudo comparativo sem controle de hazards (RTL, montador e Quartus)
├── quartus/                # Projeto Quartus do núcleo puro (mips_pipeline)
├── formal_test/            # Verificação formal SVA (forwarding_unit e controle)
├── scripts/                # Automação de simulação e métricas Quartus
├── ARCHITECTURE.md         # Guia técnico completo da arquitetura e do código-fonte
└── contexto/               # Especificação da disciplina e documentação de arquitetura
```

---

## Como Executar

**Pré-requisitos:** `Icarus Verilog`, `Python 3`, `GNU Make` e `Intel Quartus Prime 19.1 Lite` (para síntese/gravação na placa).

```bash
# Simulação e validação RTL
make test-all                        # Regressão completa (14/14 núcleo + suíte FPGA)
make pipeline_top                    # Simula o Pipeline executando assembly-mips/sort.bin
make pipeline_isa_hazards            # Suíte integrada teste_isa.bin + teste_hazards.bin
make benchmark                       # Comparativo Monociclo vs. Pipeline (build/benchmark_metrics.*)

# FPGA DE10-Lite e simulador visual
make sim-web                         # Abre o simulador visual da DE10-Lite no navegador
make fpga-build                      # Síntese completa Quartus com os 71 pinos (mips_de10_lite)
make fpga-pgm                        # Grava mips_de10_lite.sof na placa via USB-Blaster

# Métricas e estudo sem hazards
make quartus-metrics                 # Síntese comparativa (núcleo puro vs. Monociclo)
make -C pipeline_sem_hazard run      # Simula o pipeline sem hazards (original, NOPs e reordenado)
```

---

## Guias e Licença

* **Arquitetura e Código-Fonte (Guia Completo):** [`ARCHITECTURE.md`](ARCHITECTURE.md)
* **Pinagem e Operação na DE10-Lite:** [`fpga/README.md`](fpga/README.md)
* **Simulador Visual DE10-Lite:** [`simulacao/README.md`](simulacao/README.md)
* **Arquitetura Implementada:** [`contexto/arquitetura-pipeline-mips.md`](contexto/arquitetura-pipeline-mips.md)
* **Licença:** [MIT License](LICENSE)
