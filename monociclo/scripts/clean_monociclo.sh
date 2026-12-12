#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MONO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

GREEN="\033[0;32m"
BLUE="\033[0;34m"
RESET="\033[0m"

echo -e "${BLUE}==>${RESET} Limpando build e artefatos Quartus do monociclo..."
rm -rf "${MONO_DIR}/build"
rm -rf "${MONO_DIR}/quartus/db" "${MONO_DIR}/quartus/incremental_db" "${MONO_DIR}/quartus/output_files" "${MONO_DIR}/quartus/assembly-mips"
find "${MONO_DIR}/quartus" -maxdepth 1 -type f \( -name "*.qws" -o -name "*.rpt" -o -name "*.smsg" -o -name "*.summary" -o -name "*.jdi" -o -name "*.pin" -o -name "*.sld" -o -name "*.sof" -o -name "*.pof" -o -name "*.done" -o -name "*.chg" -o -name "*.qdf" -o -name "*.bak" \) -exec rm -f {} + 2>/dev/null || true
echo -e "${GREEN}[OK]${RESET} Build e artefatos Quartus do monociclo limpos com sucesso (.qpf/.qsf/.sdc preservados)."
