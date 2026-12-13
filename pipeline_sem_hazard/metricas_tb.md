# Métricas de Simulação (Testbench) — Pipeline Sem Controle de Hazards

Gerado automaticamente por `pipeline_sem_hazard/metricas_tb.py`.

| Arquitetura / Firmware | Status | Instr. Estáticas (NOPs) | Ciclos (RAM ord.) | CPI efetivo ($\div 155$) | Overhead vs. Pipe c/ Hazards | RAM `[0..4]` |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Monociclo** (`sort.bin`) | PASS | 49 (8) | 155 | 1,00 | — | `[7, 15, 42, 88, 99]` |
| **Pipeline c/ Hazards** (`sort.bin`) | PASS | 49 (8) | **195** | **1.26** | **1,00x (ref.)** | `[7, 15, 42, 88, 99]` |
| **Pipeline s/ Hazards** — Original (`sort.bin`) | **FAIL** | 49 (8 — 16.3%) | timeout (2010) | — | Corrompe dados / fluxo | `[88, 15, 42, 7, 99]` |
| **Pipeline s/ Hazards** — Bolhas mecânicas (`sort_nops.bin`) | PASS | 97 (56 — 57.7%) | **392** *(402)* | **2.53** | +101% ciclos (2.01x) / +98% código | `[7, 15, 42, 88, 99]` |
| **Pipeline s/ Hazards** — Reordenado + NOPs (`sort_reordenado.bin`) | PASS | 84 (43 — 51.2%) | **361** *(371)* | **2.33** | +85% ciclos (1.85x) / +71% código | `[7, 15, 42, 88, 99]` |

> **Nota:** `tb_mips_pipeline_no_hazard.v` executa `repeat (10) @(posedge clk)` após detectar a RAM ordenada; os valores em negrito descontam esses 10 ciclos para comparação direta com `build/benchmark_metrics.md`.  
> **Terminologia:** *Pipeline s/ Hazards* refere-se ao pipeline **sem controle de hazards** em hardware; *Pipeline c/ Hazards* refere-se ao pipeline **com controle de hazards** em hardware.
