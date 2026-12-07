SHELL := /usr/bin/env bash

ROOT_DIR := $(abspath ..)
SIM_SCRIPT := $(ROOT_DIR)/scripts/run_simulation.sh
ALL_TESTS := $(ROOT_DIR)/scripts/run_all_tests.sh
WAVES_SCRIPT := $(ROOT_DIR)/scripts/view_waves.sh

.PHONY: all help test alu datapath_aux reg_file control instr_mem data_mem \
	pipe_if_id pipe_id_ex pipe_ex_mem pipe_mem_wb forwarding_unit \
	hazard_detection_unit pipeline_top pipeline_isa_hazards benchmark \
	waves-alu waves-pipeline

all: test

help:
	@echo "Alvos disponíveis em tb/ (Testbenches RTL — MIPS Pipeline):"
	@echo "  make test                  - Executa toda a bateria de regressão (14/14 bancadas)"
	@echo "  make alu                   - Testbench da ALU"
	@echo "  make datapath_aux          - Testbench dos módulos auxiliares do datapath"
	@echo "  make reg_file              - Testbench do Register File"
	@echo "  make control               - Testbench da Unidade de Controle"
	@echo "  make instr_mem             - Testbench da Memória de Instruções"
	@echo "  make data_mem              - Testbench da Memória de Dados"
	@echo "  make pipe_if_id            - Testbench do Registrador IF/ID"
	@echo "  make pipe_id_ex            - Testbench do Registrador ID/EX"
	@echo "  make pipe_ex_mem           - Testbench do Registrador EX/MEM"
	@echo "  make pipe_mem_wb           - Testbench do Registrador MEM/WB"
	@echo "  make forwarding_unit       - Testbench da Forwarding Unit"
	@echo "  make hazard_detection_unit - Testbench da Hazard Detection Unit"
	@echo "  make pipeline_top          - Simulação do MIPS Pipeline Top-Level (Bubble Sort)"
	@echo "  make pipeline_isa_hazards  - Suíte integrada teste_isa.bin + teste_hazards.bin"
	@echo "  make benchmark             - Comparativo Monociclo vs. Pipeline (build/benchmark_metrics.*)"
	@echo "  make waves-alu             - Abre as formas de onda da ALU no GTKWave"
	@echo "  make waves-pipeline        - Abre as formas de onda do MIPS Pipeline Top no GTKWave"

test:
	@"$(ALL_TESTS)"

alu:
	@"$(SIM_SCRIPT)" alu

datapath_aux:
	@"$(SIM_SCRIPT)" datapath_aux

reg_file:
	@"$(SIM_SCRIPT)" reg_file

control:
	@"$(SIM_SCRIPT)" control_unit

instr_mem:
	@"$(SIM_SCRIPT)" instr_mem

data_mem:
	@"$(SIM_SCRIPT)" data_mem

pipe_if_id:
	@"$(SIM_SCRIPT)" pipe_if_id

pipe_id_ex:
	@"$(SIM_SCRIPT)" pipe_id_ex

pipe_ex_mem:
	@"$(SIM_SCRIPT)" pipe_ex_mem

pipe_mem_wb:
	@"$(SIM_SCRIPT)" pipe_mem_wb

forwarding_unit:
	@"$(SIM_SCRIPT)" forwarding_unit

hazard_detection_unit:
	@"$(SIM_SCRIPT)" hazard_detection_unit

pipeline_top:
	@"$(SIM_SCRIPT)" pipeline_top

pipeline_isa_hazards:
	@"$(SIM_SCRIPT)" pipeline_isa_hazards

benchmark:
	@"$(SIM_SCRIPT)" benchmark

waves-alu:
	@"$(WAVES_SCRIPT)" alu

waves-pipeline:
	@"$(WAVES_SCRIPT)" pipeline_top
