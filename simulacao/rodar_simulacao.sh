#!/usr/bin/env bash
set -euo pipefail

PYTHON="${PYTHON:-python3}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

cd "${ROOT_DIR}"

echo "==> 1. Verificando firmware oficial sort_fpga_soc..."
if [[ ! -f "${ROOT_DIR}/fpga/sort_fpga_soc.bin" || ! -f "${ROOT_DIR}/fpga/sort_fpga_soc.s" ]]; then
    "${PYTHON}" "${ROOT_DIR}/fpga/montar_sort_fpga_soc.py"
fi

MODE="${MODE:-vec}"
if [[ "${1:-}" == "lfsr" || "${1:-}" == "--lfsr" ]]; then
    MODE="lfsr"
    shift
fi

declare -a IV_PARAMS=()
if [[ "${MODE}" == "lfsr" ]]; then
    echo "==> Modo selecionado: LFSR (SW[3]=1 — sorteio pseudoaleatorio em hardware)"
    IV_PARAMS+=("-Ptb_de10_lite_sim.USE_LFSR=1")
    if [[ -n "${LFSR_TICKS:-}" ]]; then
        IV_PARAMS+=("-Ptb_de10_lite_sim.LFSR_TICKS=${LFSR_TICKS}")
    fi
else
    if [[ $# -eq 0 ]]; then
        VEC_DIGITS=(9 5 8 2 7 1)
    elif [[ $# -eq 6 ]]; then
        VEC_DIGITS=("$@")
    else
        echo "[ERRO] Informe exatamente 6 digitos inteiros (0..9) ou use MODE=lfsr." >&2
        exit 1
    fi

    VEC_HEX="24'h"
    for d in "${VEC_DIGITS[@]}"; do
        if [[ ! "${d}" =~ ^[0-9]$ ]]; then
            echo "[ERRO] Digito invalido '${d}': esperado inteiro de 0 a 9." >&2
            exit 1
        fi
        VEC_HEX+="${d}"
    done
    echo "==> Modo selecionado: Vetor [${VEC_DIGITS[*]}] (DEFAULT_VEC=${VEC_HEX})"
    IV_PARAMS+=("-Ptb_de10_lite_sim.DEFAULT_VEC=${VEC_HEX}")
fi

echo "==> 2. Compilando wrapper REAL DE10-Lite + SoC + 19 modulos Golden RTL (iverilog -g2012 -Wall)..."
iverilog -g2012 -Wall \
    "${IV_PARAMS[@]}" \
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
    "${ROOT_DIR}/fpga/lfsr_vec_gen.v" \
    "${ROOT_DIR}/fpga/mips_pipeline_soc.v" \
    "${ROOT_DIR}/fpga/seven_seg_decoder.v" \
    "${ROOT_DIR}/fpga/de10_lite_top.v" \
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
