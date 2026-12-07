SHELL := /usr/bin/env bash

PYTHON ?= python3
VEC    ?= 9 5 8 2 7 1
FPS    ?= 12

.PHONY: all help check-python run preset-padrao preset-pior preset-melhor \
        preset-repetidos preset-lfsr web terminal step summary waves clean

all: run

help:
	@echo "Alvos disponíveis (DE10-Lite / MIPS Pipeline):"
	@echo "  make run [VEC=\"9 5 8 2 7 1\"] - Compila e executa a simulação RTL + gera trace"
	@echo "  make preset-padrao           - Simula vetor padrão [9, 5, 8, 2, 7, 1]"
	@echo "  make preset-pior             - Simula pior caso [9, 8, 6, 4, 2, 0] (15 swaps)"
	@echo "  make preset-melhor           - Simula melhor caso [1, 2, 3, 5, 7, 9] (0 swaps)"
	@echo "  make preset-repetidos        - Simula vetor com repetidos [5, 2, 8, 2, 1, 5]"
	@echo "  make preset-lfsr             - Simula sorteio LFSR real da placa (SW[3]=1)"
	@echo "  make web                     - Abre o simulador visual HTML no navegador"
	@echo "  make terminal [FPS=12]       - Animação ao vivo dos displays HEX no terminal"
	@echo "  make step                    - Avança ciclo a ciclo no terminal (Enter)"
	@echo "  make summary                 - Imprime resumo das transições do vetor"
	@echo "  make waves                   - Abre as formas de onda no GTKWave"
	@echo "  make clean                   - Remove artefatos gerados (mantém fontes limpos)"
	@echo ""
	@echo "Requisitos: Python 3.7+ (apenas biblioteca padrão, sem .venv) e Icarus Verilog (iverilog/vvp)."

check-python:
	@if ! command -v "$(PYTHON)" >/dev/null 2>&1; then \
		echo ""; \
		echo "[ERRO] Interpretador '$(PYTHON)' não encontrado."; \
		echo "       Esta simulação requer Python 3.7 ou superior (sem pacotes externos/.venv)."; \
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

run: check-python
	@PYTHON="$(PYTHON)" ./rodar_simulacao.sh $(VEC)

preset-padrao: check-python
	@PYTHON="$(PYTHON)" ./rodar_simulacao.sh 9 5 8 2 7 1

preset-pior: check-python
	@PYTHON="$(PYTHON)" ./rodar_simulacao.sh 9 8 6 4 2 0

preset-melhor: check-python
	@PYTHON="$(PYTHON)" ./rodar_simulacao.sh 1 2 3 5 7 9

preset-repetidos: check-python
	@PYTHON="$(PYTHON)" ./rodar_simulacao.sh 5 2 8 2 1 5

preset-lfsr: check-python
	@MODE=lfsr PYTHON="$(PYTHON)" ./rodar_simulacao.sh

trace_data.js trace_fpga.json de10_lite_sim.vcd:
	@$(MAKE) --no-print-directory check-python
	@PYTHON="$(PYTHON)" ./rodar_simulacao.sh $(VEC)

web: check-python trace_data.js
	@$(PYTHON) -c "import pathlib, webbrowser; p = pathlib.Path('simulador_de10_lite.html').resolve().as_uri(); ok = webbrowser.open(p); print('Abrindo no navegador:' if ok else 'Abra no navegador:', p)"

terminal: check-python trace_fpga.json
	@$(PYTHON) simular_terminal.py --swaps-only --fps $(FPS)

step: check-python trace_fpga.json
	@$(PYTHON) simular_terminal.py --step

summary: check-python trace_fpga.json
	@$(PYTHON) simular_terminal.py --summary

waves: de10_lite_sim.vcd
	@gtkwave de10_lite_sim.vcd

clean:
	@rm -f de10_lite_sim.vvp de10_lite_sim.vcd trace_raw.csv \
	       trace_fpga.json trace_data.js
	@echo "[OK] Artefatos de simulação removidos."
