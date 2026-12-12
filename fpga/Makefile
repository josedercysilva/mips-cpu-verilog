SHELL := /usr/bin/env bash

PYTHON          ?= python3
ROOT_DIR        := $(abspath ..)
QUARTUS_BIN_DIR ?=
export QUARTUS_BIN_DIR
QUARTUS_RUN     := $(ROOT_DIR)/scripts/quartus_env.sh
QUARTUS_DIR     := $(abspath quartus)
QUARTUS_REV     := mips_de10_lite

SRC_RTL := \
	src/datapath/pc.v \
	src/datapath/adder.v \
	src/datapath/sign_extend.v \
	src/datapath/mux2to1.v \
	src/datapath/mux3to1.v \
	src/datapath/mux4to1.v \
	src/datapath/reg_file.v \
	src/datapath/alu.v \
	src/control/main_control.v \
	src/control/alu_control.v \
	src/control/control_unit.v \
	src/memory/instr_mem.v \
	src/memory/data_mem.v \
	src/pipeline/pipe_if_id.v \
	src/pipeline/pipe_id_ex.v \
	src/pipeline/pipe_ex_mem.v \
	src/pipeline/pipe_mem_wb.v \
	src/hazard/forwarding_unit.v \
	src/hazard/hazard_detection_unit.v

IVERILOG_INC := \
	-I src/datapath \
	-I src/control \
	-I src/memory \
	-I src/pipeline \
	-I src/hazard

.PHONY: all help check-python firmware test-soc test-top test waves-soc waves-top map build sta pgm quartus-clean clean

all: test

help:
	@echo "Alvos disponíveis (FPGA DE10-Lite / SoC MIPS Pipeline):"
	@echo "  make firmware   - Gera sort_fpga_soc.s e sort_fpga_soc.bin (MMIO)"
	@echo "  make test-soc   - Compila e executa tb_mips_pipeline_soc (LFSR + MMIO)"
	@echo "  make test-top   - Compila e executa tb_de10_lite_top (Wrapper DE10-Lite)"
	@echo "  make test       - Executa toda a suíte de testes da camada FPGA"
	@echo "  make waves-soc  - Abre tb_mips_pipeline_soc.vcd no GTKWave"
	@echo "  make waves-top  - Abre tb_de10_lite_top.vcd no GTKWave"
	@echo "  make map        - Executa Analise e Elaboracao no Quartus ($(QUARTUS_REV))"
	@echo "  make build      - Sintese completa no Quartus (map -> fit -> asm -> sta)"
	@echo "  make sta        - Executa somente Timing Analyzer (quartus_sta)"
	@echo "  make pgm          - Grava fpga/quartus/output_files/$(QUARTUS_REV).sof na DE10-Lite via USB-Blaster"
	@echo "  make quartus-clean- Remove artefatos gerados do Quartus (preserva .qpf/.qsf/.sdc)"
	@echo "  make clean        - Remove artefatos de simulação e Quartus (pronto para envio)"
	@echo ""
	@echo "Requisitos: Python 3.7+ (apenas biblioteca padrão, sem .venv) e Icarus Verilog (iverilog/vvp)."

check-python:
	@if ! command -v "$(PYTHON)" >/dev/null 2>&1; then \
		echo ""; \
		echo "[ERRO] Interpretador '$(PYTHON)' não encontrado."; \
		echo "       Este alvo requer Python 3.7 ou superior (sem pacotes externos/.venv)."; \
		echo "       Instale no Linux (ex.: sudo apt install python3) ou informe: make PYTHON=python3.10"; \
		echo ""; \
		exit 1; \
	fi
	@if ! "$(PYTHON)" -c "import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)"; then \
		VER=$$("$(PYTHON)" -c "import sys; print('.'.join(map(str, sys.version_info[:3])))"); \
		echo ""; \
		echo "[ERRO] Python $$VER encontrado em '$(PYTHON)', mas é necessário Python 3.7 ou superior."; \
		echo "       Atualize o Python ou informe um binário compatível: make PYTHON=python3.10"; \
		echo ""; \
		exit 1; \
	fi

firmware: check-python
	@$(PYTHON) montar_sort_fpga_soc.py

sort_fpga_soc.bin:
	@$(MAKE) --no-print-directory firmware

test-soc: sort_fpga_soc.bin
	@cd "$(ROOT_DIR)" && \
		iverilog -g2012 -Wall $(IVERILOG_INC) \
			-o fpga/tb_mips_pipeline_soc.vvp \
			$(SRC_RTL) \
			fpga/lfsr_vec_gen.v \
			fpga/mips_pipeline_soc.v \
			fpga/tb_mips_pipeline_soc.v && \
		vvp fpga/tb_mips_pipeline_soc.vvp

test-top: sort_fpga_soc.bin
	@cd "$(ROOT_DIR)" && \
		iverilog -g2012 -Wall $(IVERILOG_INC) \
			-o fpga/tb_de10_lite_top.vvp \
			$(SRC_RTL) \
			fpga/lfsr_vec_gen.v \
			fpga/mips_pipeline_soc.v \
			fpga/seven_seg_decoder.v \
			fpga/de10_lite_top.v \
			fpga/tb_de10_lite_top.v && \
		vvp fpga/tb_de10_lite_top.vvp

test: test-soc test-top

tb_mips_pipeline_soc.vcd:
	@$(MAKE) --no-print-directory test-soc

tb_de10_lite_top.vcd:
	@$(MAKE) --no-print-directory test-top

waves-soc: tb_mips_pipeline_soc.vcd
	@gtkwave tb_mips_pipeline_soc.vcd

waves-top: tb_de10_lite_top.vcd
	@gtkwave tb_de10_lite_top.vcd

map: sort_fpga_soc.bin
	@mkdir -p "$(QUARTUS_DIR)/fpga"
	@cp sort_fpga_soc.bin "$(QUARTUS_DIR)/fpga/sort_fpga_soc.bin"
	@echo "==> [$(QUARTUS_REV)] Analise e Elaboracao (quartus_map)..."
	@cd "$(QUARTUS_DIR)" && "$(QUARTUS_RUN)" quartus_map $(QUARTUS_REV) --analysis_and_elaboration

build: sort_fpga_soc.bin
	@mkdir -p "$(QUARTUS_DIR)/fpga"
	@cp sort_fpga_soc.bin "$(QUARTUS_DIR)/fpga/sort_fpga_soc.bin"
	@cd "$(QUARTUS_DIR)" && \
		echo "==> [$(QUARTUS_REV)] [1/4] Analise e Sintese (quartus_map)..." && \
		"$(QUARTUS_RUN)" quartus_map $(QUARTUS_REV) && \
		echo "==> [$(QUARTUS_REV)] [2/4] Mapeamento e Roteamento (quartus_fit)..." && \
		"$(QUARTUS_RUN)" quartus_fit $(QUARTUS_REV) && \
		echo "==> [$(QUARTUS_REV)] [3/4] Geracao do Bitstream .sof (quartus_asm)..." && \
		"$(QUARTUS_RUN)" quartus_asm $(QUARTUS_REV) && \
		echo "==> [$(QUARTUS_REV)] [4/4] Analise Temporal Estatica (quartus_sta)..." && \
		"$(QUARTUS_RUN)" quartus_sta $(QUARTUS_REV)
	@echo "[OK] Bitstream gerado em fpga/quartus/output_files/$(QUARTUS_REV).sof"

sta:
	@echo "==> [$(QUARTUS_REV)] Executando Timing Analyzer (quartus_sta)..."
	@cd "$(QUARTUS_DIR)" && "$(QUARTUS_RUN)" quartus_sta $(QUARTUS_REV)

pgm:
	@if [ ! -f "$(QUARTUS_DIR)/output_files/$(QUARTUS_REV).sof" ]; then \
		echo "[ERRO] Bitstream nao encontrado em fpga/quartus/output_files/$(QUARTUS_REV).sof"; \
		echo "       Execute antes: make -C fpga build"; \
		exit 1; \
	fi
	@echo "Verificando conexao JTAG com a placa DE10-Lite..."
	@"$(QUARTUS_RUN)" jtagconfig
	@echo "Gravando bitstream na placa DE10-Lite..."
	@cd "$(QUARTUS_DIR)" && "$(QUARTUS_RUN)" quartus_pgm -m jtag -c 1 -o "p;output_files/$(QUARTUS_REV).sof"

quartus-clean:
	@rm -rf "$(QUARTUS_DIR)/db" "$(QUARTUS_DIR)/incremental_db" "$(QUARTUS_DIR)/output_files" "$(QUARTUS_DIR)/fpga"
	@find "$(QUARTUS_DIR)" -maxdepth 1 -type f \( -name "*.qws" -o -name "*.rpt" -o -name "*.smsg" -o -name "*.summary" -o -name "*.jdi" -o -name "*.pin" -o -name "*.sld" -o -name "*.sof" -o -name "*.pof" -o -name "*.done" -o -name "*.chg" -o -name "*.qdf" -o -name "*.bak" \) -exec rm -f {} + 2>/dev/null || true
	@echo "[OK] Artefatos gerados do Quartus em fpga/ removidos (.qpf/.qsf/.sdc preservados)."

clean: quartus-clean
	@rm -f *.vvp *.vcd
	@echo "[OK] Artefatos de simulação e Quartus em fpga/ removidos."
