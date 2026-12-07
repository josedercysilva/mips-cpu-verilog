#!/usr/bin/env bash
# Ponto unico de resolucao de ambiente do Intel Quartus Prime no repositorio.
# Pode ser carregado via `source scripts/quartus_env.sh` ou executado diretamente:
#   ./scripts/quartus_env.sh <ferramenta_quartus> [argumentos...]

_quartus_prepend_path() {
    local dir="$1"
    if [ -d "${dir}" ]; then
        case ":${PATH}:" in
            *":${dir}:"*) ;;
            *) export PATH="${dir}:${PATH}" ;;
        esac
    fi
}

quartus_resolve_env() {
    if [ -n "${QUARTUS_BIN_DIR:-}" ]; then
        if [ -d "${QUARTUS_BIN_DIR}" ]; then
            _quartus_prepend_path "${QUARTUS_BIN_DIR}"
        else
            echo "[ERRO] QUARTUS_BIN_DIR aponta para um diretorio inexistente: ${QUARTUS_BIN_DIR}" >&2
            return 1
        fi
    fi

    if ! command -v quartus_map >/dev/null 2>&1; then
        if [ -f "${HOME}/.config/quartus.env" ]; then
            # shellcheck disable=SC1091
            . "${HOME}/.config/quartus.env"
        fi
    fi

    if ! command -v quartus_map >/dev/null 2>&1; then
        local had_nullglob=0
        shopt -q nullglob && had_nullglob=1
        shopt -s nullglob

        local -a candidates=(
            "${HOME}/01-dev/programas/opt_intel/quartus/bin"
            "${HOME}/intelFPGA_lite"/*/quartus/bin
            "${HOME}/intelFPGA"/*/quartus/bin
            "/opt/intelFPGA_lite"/*/quartus/bin
            "/opt/intelFPGA"/*/quartus/bin
            "/opt/altera"/*/quartus/bin
        )

        (( had_nullglob )) || shopt -u nullglob

        local cand
        for cand in "${candidates[@]}"; do
            if [ -x "${cand}/quartus_map" ]; then
                _quartus_prepend_path "${cand}"
                break
            fi
        done
    fi

    return 0
}

ensure_quartus_tool() {
    local tool="$1"
    quartus_resolve_env || return 1

    if ! command -v "${tool}" >/dev/null 2>&1; then
        {
            echo "[ERRO] Ferramenta '${tool}' do Intel Quartus Prime nao encontrada."
            echo "       Locais verificados: PATH, ~/.config/quartus.env e diretorios padrao Intel/Altera."
            echo "       Como corrigir: configure ~/.config/quartus.env ou execute:"
            echo "         make QUARTUS_BIN_DIR=/caminho/para/quartus/bin <alvo>"
        } >&2
        return 1
    fi

    return 0
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    set -euo pipefail
    if [ "$#" -lt 1 ]; then
        echo "Uso: $0 <ferramenta_quartus> [argumentos...]" >&2
        exit 1
    fi
    ensure_quartus_tool "$1" || exit 1
    exec "$@"
fi
