#!/usr/bin/env bash
set -euo pipefail

PYTHON="${PYTHON:-python3}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"

cd "${ROOT_DIR}"

echo "==> 1. Montando firmware sort_fpga..."
"${PYTHON}" "${SCRIPT_DIR}/montar_sort_fpga.py" "$@"

echo "==> 2. Compilando wrapper DE10-Lite + MIPS Pipeline real (iverilog -g2012 -Wall)..."
iverilog -g2012 -Wall \
    -I "${ROOT_DIR}/src/datapath" \
    -I "${ROOT_DIR}/src/control" \
    -I "${ROOT_DIR}/src/memory" \
    -I "${ROOT_DIR}/src/pipeline" \
    -I "${ROOT_DIR}/src/hazard" \
    -o "${SCRIPT_DIR}/de10_lite_sim.vvp" \
    "${ROOT_DIR}/src/datapath/pc.v" \
    "${ROOT_DIR}/src/datapath/adder.v" \
    "${ROOT_DIR}/src/datapath/sign_extend.v" \
    "${ROOT_DIR}/src/datapath/mux2to1.v" \
    "${ROOT_DIR}/src/datapath/mux3to1.v" \
    "${ROOT_DIR}/src/datapath/mux4to1.v" \
    "${ROOT_DIR}/src/datapath/reg_file.v" \
    "${ROOT_DIR}/src/datapath/alu.v" \
    "${ROOT_DIR}/src/control/main_control.v" \
    "${ROOT_DIR}/src/control/alu_control.v" \
    "${ROOT_DIR}/src/control/control_unit.v" \
    "${ROOT_DIR}/src/memory/instr_mem.v" \
    "${ROOT_DIR}/src/memory/data_mem.v" \
    "${ROOT_DIR}/src/pipeline/pipe_if_id.v" \
    "${ROOT_DIR}/src/pipeline/pipe_id_ex.v" \
    "${ROOT_DIR}/src/pipeline/pipe_ex_mem.v" \
    "${ROOT_DIR}/src/pipeline/pipe_mem_wb.v" \
    "${ROOT_DIR}/src/hazard/forwarding_unit.v" \
    "${ROOT_DIR}/src/hazard/hazard_detection_unit.v" \
    "${ROOT_DIR}/src/mips_pipeline_top.v" \
    "${SCRIPT_DIR}/seven_seg_decoder.v" \
    "${SCRIPT_DIR}/de10_lite_top.v" \
    "${SCRIPT_DIR}/tb_de10_lite_sim.v"

echo "==> 3. Executando simulacao RTL (vvp)..."
vvp "${SCRIPT_DIR}/de10_lite_sim.vvp"

echo "==> 4. Gerando trace visual para Web e Terminal..."
"${PYTHON}" "${SCRIPT_DIR}/gerar_trace_web.py"

echo ""
"${PYTHON}" "${SCRIPT_DIR}/simular_terminal.py" --summary

echo ""
echo "Arquivos prontos:"
echo "  - Simulador interativo (navegador): ${SCRIPT_DIR}/simulador_de10_lite.html"
echo "  - Animacao no terminal:             python3 ${SCRIPT_DIR}/simular_terminal.py --swaps-only"
echo "  - Formas de onda (GTKWave):         gtkwave ${SCRIPT_DIR}/de10_lite_sim.vcd"
