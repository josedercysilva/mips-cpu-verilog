SHELL := /usr/bin/env bash

QUARTUS_BIN_DIR ?=
export QUARTUS_BIN_DIR
QUARTUS_RUN := $(CURDIR)/scripts/quartus_env.sh

.PHONY: all help test test-all pipeline_top pipeline_isa_hazards benchmark \
	waves waves-pipeline fpga-test fpga-build fpga-pgm sim-web \
	quartus quartus-build quartus-build-monociclo quartus-sta quartus-metrics clean distclean

all: pipeline_top

help:
	@echo "Alvos principais (MIPS Pipeline 32 bits — Entrega Final):"
	@echo ""
	@echo "  Simulação e Validação (Icarus Verilog / GTKWave):"
	@echo "    make test                  - Bateria de regressão do núcleo (14/14 bancadas em tb/)"
	@echo "    make test-all              - Regressão completa (14/14 núcleo + suíte FPGA)"
	@echo "    make pipeline_top          - Simula o MIPS Pipeline executando assembly-mips/sort.bin"
	@echo "    make pipeline_isa_hazards  - Executa a suíte integrada teste_isa.bin + teste_hazards.bin"
	@echo "    make benchmark             - Comparativo Monociclo vs. Pipeline (build/benchmark_metrics.*)"
	@echo "    make waves                 - Abre as formas de onda do MIPS Pipeline no GTKWave"
	@echo ""
	@echo "  FPGA DE10-Lite e Simulador Visual (delegando para fpga/ e simulacao/):"
	@echo "    make fpga-test             - Executa os testbenches do SoC MMIO e wrapper DE10-Lite"
	@echo "    make fpga-build            - Síntese completa Quartus com os 71 pinos (mips_de10_lite)"
	@echo "    make fpga-pgm              - Grava mips_de10_lite.sof na DE10-Lite via USB-Blaster"
	@echo "    make sim-web               - Abre o simulador visual da DE10-Lite no navegador"
	@echo ""
	@echo "  Síntese Comparativa Quartus (Núcleo Puro vs. Monociclo):"
	@echo "    make quartus               - Análise e Elaboração rápida do núcleo (mips_pipeline)"
	@echo "    make quartus-build         - Compilação completa do núcleo (map -> fit -> asm -> sta)"
	@echo "    make quartus-build-monociclo - Compilação completa do baseline Monociclo"
	@echo "    make quartus-sta           - Timing Analyzer do núcleo (Fmax / Slack)"
	@echo "    make quartus-metrics       - Sintetiza pendentes e gera build/quartus_metrics.{md,tex}"
	@echo ""
	@echo "  Utilidades:"
	@echo "    make clean                 - Remove .vvp/.vcd de simulação (preserva síntese Quartus e métricas)"
	@echo "    make distclean             - Limpeza total (inclui build/, relatórios e bitstreams do Quartus)"
	@echo ""
	@echo "  Sub-Makefiles especializados:"
	@echo "    make -C tb help            - Testbenches unitários individuais (alu, reg_file, etc.)"
	@echo "    make -C fpga help          - Firmware, simulações e síntese DE10-Lite"
	@echo "    make -C simulacao help     - Simulador interativo web/terminal e presets"
	@echo "    make -C monociclo run      - Executa o baseline Monociclo da Entrega 02"
	@echo "    make -C docs help          - Compilação LaTeX (relatório IEEE e slides Beamer)"

pipeline_top:
	@./scripts/run_simulation.sh pipeline_top

pipeline_isa_hazards:
	@./scripts/run_simulation.sh pipeline_isa_hazards

benchmark:
	@./scripts/run_simulation.sh benchmark

test:
	@./scripts/run_all_tests.sh

test-all: test fpga-test

fpga-test:
	@$(MAKE) -C fpga test

fpga-build:
	@$(MAKE) -C fpga build

fpga-pgm:
	@$(MAKE) -C fpga pgm

sim-web:
	@$(MAKE) -C simulacao web

PIPELINE_SYNTH_DEPS  := $(wildcard src/*.v src/*/*.v) quartus/mips_pipeline.qsf quartus/mips_pipeline.sdc assembly-mips/sort.bin
MONOCICLO_SYNTH_DEPS := $(wildcard monociclo/src/*.v src/control/*.v src/datapath/*.v src/memory/*.v) monociclo/quartus/mips_monociclo.qsf monociclo/quartus/mips_monociclo.sdc assembly-mips/sort.bin

quartus/output_files/mips_pipeline.sta.rpt: $(PIPELINE_SYNTH_DEPS)
	@./scripts/run_quartus_flow.sh quartus mips_pipeline

monociclo/quartus/output_files/mips_monociclo.sta.rpt: $(MONOCICLO_SYNTH_DEPS)
	@./scripts/run_quartus_flow.sh monociclo/quartus mips_monociclo

quartus:
	@echo "Executando Análise e Elaboração no Intel Quartus Prime..."
	@mkdir -p quartus/assembly-mips
	@cp assembly-mips/sort.bin quartus/assembly-mips/
	@cd quartus && "$(QUARTUS_RUN)" quartus_map mips_pipeline --analysis_and_elaboration
	@python3 scripts/quartus_metrics.py --project pipeline

quartus-build:
	@./scripts/run_quartus_flow.sh quartus mips_pipeline
	@python3 scripts/quartus_metrics.py --markdown build/quartus_metrics.md --latex build/quartus_metrics.tex

quartus-build-monociclo:
	@./scripts/run_quartus_flow.sh monociclo/quartus mips_monociclo

quartus-sta:
	@echo "Executando Timing Analyzer (quartus_sta)..."
	@cd quartus && "$(QUARTUS_RUN)" quartus_sta mips_pipeline
	@python3 scripts/quartus_metrics.py

quartus-metrics: quartus/output_files/mips_pipeline.sta.rpt monociclo/quartus/output_files/mips_monociclo.sta.rpt
	@mkdir -p build
	@python3 scripts/quartus_metrics.py --markdown build/quartus_metrics.md --latex build/quartus_metrics.tex

waves:
	@./scripts/view_waves.sh pipeline_top

waves-pipeline:
	@./scripts/view_waves.sh pipeline_top

clean:
	@./scripts/clean.sh

distclean:
	@./scripts/clean.sh --all
