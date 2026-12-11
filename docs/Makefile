SHELL := /usr/bin/env bash

.PHONY: all help relatorio apresentacao

all: relatorio

help:
	@echo "Alvos disponíveis em docs/ (Documentação LaTeX via Tectonic):"
	@echo "  make relatorio     - Compila o relatório técnico IEEE (docs/relatorio/)"
	@echo "  make apresentacao  - Compila os slides Beamer (docs/apresentacao/)"
	@echo "  make all           - Compila relatório"
	@echo ""
	@echo "Os PDFs finais compilados são mantidos em docs/relatorio/."

relatorio:
	@cd relatorio && ./compilar.sh

apresentacao:
	@if [ -f apresentacao/compilar.sh ]; then cd apresentacao && ./compilar.sh; else echo "Apresentação ainda não criada."; fi
