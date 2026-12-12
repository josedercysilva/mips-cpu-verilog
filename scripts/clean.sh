#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

GREEN="\033[0;32m"
BLUE="\033[0;34m"
RESET="\033[0m"

MODE="${1:-}"
if [[ -n "${MODE}" && "${MODE}" != "--all" ]]; then
    echo "Uso: $0 [--all]" >&2
    exit 1
fi

echo -e "${BLUE}==>${RESET} Limpando artefatos rápidos de simulação (.vvp, .vcd, a.out)..."
for dir in "${ROOT_DIR}/build" "${ROOT_DIR}/monociclo/build"; do
    if [[ -d "${dir}" ]]; then
        find "${dir}" -maxdepth 1 -type f \( -name "*.vvp" -o -name "*.vcd" -o -name "a.out" -o -name "dump.vcd" \) -exec rm -f {} +
    fi
done
find "${ROOT_DIR}" -maxdepth 2 -type f \( -name "*.vvp" -o -name "*.vcd" -o -name "a.out" -o -name "dump.vcd" \) -exec rm -f {} +

if [[ "${MODE}" == "--all" ]]; then
    echo -e "${BLUE}==>${RESET} Removendo diretórios de build e artefatos do Intel Quartus Prime..."
    rm -rf "${ROOT_DIR}/build" "${ROOT_DIR}/monociclo/build" "${ROOT_DIR}/pipeline_sem_hazard/build"
    rm -rf "${ROOT_DIR}/quartus/db" "${ROOT_DIR}/quartus/incremental_db" "${ROOT_DIR}/quartus/output_files" "${ROOT_DIR}/quartus/assembly-mips"
    rm -rf "${ROOT_DIR}/fpga/quartus/db" "${ROOT_DIR}/fpga/quartus/incremental_db" "${ROOT_DIR}/fpga/quartus/output_files" "${ROOT_DIR}/fpga/quartus/fpga"
    rm -rf "${ROOT_DIR}/monociclo/quartus/db" "${ROOT_DIR}/monociclo/quartus/incremental_db" "${ROOT_DIR}/monociclo/quartus/output_files" "${ROOT_DIR}/monociclo/quartus/assembly-mips"
    rm -rf "${ROOT_DIR}/pipeline_sem_hazard/quartus/db" "${ROOT_DIR}/pipeline_sem_hazard/quartus/incremental_db" "${ROOT_DIR}/pipeline_sem_hazard/quartus/output_files"
    find "${ROOT_DIR}/quartus" "${ROOT_DIR}/fpga/quartus" "${ROOT_DIR}/monociclo/quartus" "${ROOT_DIR}/pipeline_sem_hazard/quartus" -type f \( -name "*.qws" -o -name "*.rpt" -o -name "*.smsg" -o -name "*.summary" -o -name "*.jdi" -o -name "*.pin" -o -name "*.sld" \) -exec rm -f {} + 2>/dev/null || true
    echo -e "${GREEN}[OK]${RESET} Limpeza completa concluída com sucesso."
else
    echo -e "${GREEN}[OK]${RESET} Limpeza rápida concluída (síntese Quartus e métricas preservadas; use 'make distclean' para limpeza total)."
fi
