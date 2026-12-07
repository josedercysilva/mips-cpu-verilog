SHELL := /usr/bin/env bash

.PHONY: all help relatorio apresentacao

all: relatorio apresentacao

help:
	@echo "Alvos disponíveis em docs/ (Documentação LaTeX via Tectonic):"
	@echo "  make relatorio     - Compila o relatório técnico IEEE (docs/relatorio/)"
	@echo "  make apresentacao  - Compila os slides Beamer (docs/apresentacao/)"
	@echo "  make all           - Compila relatório e apresentação"
	@echo ""
	@echo "Os PDFs finais compilados são mantidos em docs/relatorio/ e docs/apresentacao/."

relatorio:
	@cd relatorio && ./compilar.sh

apresentacao:
	@cd apresentacao && ./compilar.sh
