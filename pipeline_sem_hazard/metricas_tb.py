#!/usr/bin/env python3
"""Executa o testbench do pipeline sem hazards e gera pipeline_sem_hazard/metricas_tb.md."""

from __future__ import annotations

import re
import subprocess
from pathlib import Path
from typing import Dict, List, Tuple

BASE_DIR = Path(__file__).resolve().parent
ROOT_DIR = BASE_DIR.parent
BUILD_DIR = BASE_DIR / "build"

RTL_SRCS = [
    "../src/datapath/pc.v",
    "../src/datapath/adder.v",
    "../src/datapath/alu.v",
    "../src/datapath/reg_file.v",
    "../src/datapath/sign_extend.v",
    "../src/pipeline/pipe_if_id.v",
    "../src/pipeline/pipe_id_ex.v",
    "../src/pipeline/pipe_ex_mem.v",
    "../src/pipeline/pipe_mem_wb.v",
    "../src/control/main_control.v",
    "../src/control/alu_control.v",
    "../src/memory/instr_mem.v",
    "../src/memory/data_mem.v",
    "mips_pipeline_no_hazard_top.v",
    "tb_mips_pipeline_no_hazard.v",
]

SCENARIOS = [
    ("Original (`sort.bin`)", "../assembly-mips/sort.bin", "sort_orig"),
    ("Bolhas mecânicas (`sort_nops.bin`)", "sort_nops.bin", "sort_nops"),
    ("Reordenado + NOPs (`sort_reordenado.bin`)", "sort_reordenado.bin", "sort_reordenado"),
]


def count_bin_instructions(bin_path: Path) -> Tuple[int, int]:
    """Retorna (total_instrucoes, total_nops) de um arquivo .bin."""
    lines = [ln.strip() for ln in bin_path.read_text(encoding="utf-8").splitlines() if ln.strip()]
    nops = sum(1 for ln in lines if ln == "0" * 32)
    return len(lines), nops


def read_baseline_cycles() -> Tuple[int, int]:
    """Lê ciclos de Monociclo e Pipeline c/ Hazards de ../build/benchmark_metrics.md."""
    bm_path = ROOT_DIR / "build" / "benchmark_metrics.md"
    if bm_path.is_file():
        for line in bm_path.read_text(encoding="utf-8").splitlines():
            if "sort.bin (RAM ordenada)" in line:
                cols = [c.strip() for c in line.strip("|").split("|")]
                if len(cols) >= 4:
                    return int(cols[1]), int(cols[3])
    return 155, 195


def run_scenario(init_file: str, tag: str) -> Dict[str, str]:
    """Compila com iverilog, executa vvp e extrai métricas da saída."""
    vvp_path = BUILD_DIR / f"sim_{tag}.vvp"
    vcd_path = BUILD_DIR / f"{tag}.vcd"
    cmd_compile = [
        "iverilog",
        "-g2012",
        "-P", f'tb_mips_pipeline_no_hazard.INIT_FILE="{init_file}"',
        "-P", f'tb_mips_pipeline_no_hazard.VCD_FILE="{vcd_path.relative_to(BASE_DIR)}"',
        "-o", str(vvp_path.relative_to(BASE_DIR)),
        *RTL_SRCS,
    ]
    subprocess.run(cmd_compile, cwd=BASE_DIR, check=True)
    res = subprocess.run(["vvp", str(vvp_path.relative_to(BASE_DIR))], cwd=BASE_DIR, check=True, capture_output=True, text=True)
    out = res.stdout

    cycles_m = re.search(r"Ciclos\s*:\s*(\d+)", out)
    ram_m = re.search(r"RAM\[0\.\.4\]\s*:\s*(\[[^\]]+\])", out)
    status_m = re.search(r"Status\s*:\s*(PASS|FAIL[^\n]*)", out)
    return {
        "cycles": cycles_m.group(1) if cycles_m else "N/A",
        "ram": ram_m.group(1).strip() if ram_m else "N/A",
        "status": status_m.group(1).strip() if status_m else "N/A",
    }


def main() -> None:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    subprocess.run(["python3", "montar_sem_hazard.py"], cwd=BASE_DIR, check=True)

    mono_cycles, pipe_cycles = read_baseline_cycles()
    orig_total, orig_nops = count_bin_instructions(ROOT_DIR / "assembly-mips" / "sort.bin")

    rows: List[str] = [
        "# Métricas de Simulação (Testbench) — Pipeline Sem Controle de Hazards",
        "",
        "Gerado automaticamente por `pipeline_sem_hazard/metricas_tb.py`.",
        "",
        "| Arquitetura / Firmware | Status | Instr. Estáticas (NOPs) | Ciclos (RAM ord.) | CPI efetivo ($\\div 155$) | Overhead vs. Pipe c/ Hazards | RAM `[0..4]` |",
        "| :--- | :---: | :---: | :---: | :---: | :---: | :--- |",
        f"| **Monociclo** (`sort.bin`) | PASS | {orig_total} ({orig_nops}) | {mono_cycles} | 1,00 | — | `[7, 15, 42, 88, 99]` |",
        f"| **Pipeline c/ Hazards** (`sort.bin`) | PASS | {orig_total} ({orig_nops}) | **{pipe_cycles}** | **{pipe_cycles / mono_cycles:.2f}** | **1,00x (ref.)** | `[7, 15, 42, 88, 99]` |",
    ]

    for label, init_file, tag in SCENARIOS:
        bin_path = (BASE_DIR / init_file).resolve()
        total, nops = count_bin_instructions(bin_path)
        nop_pct = (100.0 * nops / total) if total else 0.0
        sim = run_scenario(init_file, tag)
        raw_cycles = int(sim["cycles"])
        is_pass = sim["status"].startswith("PASS")

        if is_pass:
            ord_cycles = raw_cycles - 10
            cpi = ord_cycles / mono_cycles
            ovh_cyc = (ord_cycles / pipe_cycles - 1.0) * 100.0
            ovh_ratio = ord_cycles / pipe_cycles
            ovh_code = (total / orig_total - 1.0) * 100.0
            cyc_str = f"**{ord_cycles}** *({raw_cycles})*"
            cpi_str = f"**{cpi:.2f}**"
            ovh_str = f"+{ovh_cyc:.0f}% ciclos ({ovh_ratio:.2f}x) / +{ovh_code:.0f}% código"
            st_str = "PASS"
        else:
            cyc_str = f"timeout ({raw_cycles})"
            cpi_str = "—"
            ovh_str = "Corrompe dados / fluxo"
            st_str = "**FAIL**"

        rows.append(
            f"| **Pipeline s/ Hazards** — {label} | {st_str} | {total} ({nops} — {nop_pct:.1f}%) | {cyc_str} | {cpi_str} | {ovh_str} | `{sim['ram']}` |"
        )

    rows.extend([
        "",
        "> **Nota:** `tb_mips_pipeline_no_hazard.v` executa `repeat (10) @(posedge clk)` após detectar a RAM ordenada; os valores em negrito descontam esses 10 ciclos para comparação direta com `build/benchmark_metrics.md`.  ",
        "> **Terminologia:** *Pipeline s/ Hazards* refere-se ao pipeline **sem controle de hazards** em hardware; *Pipeline c/ Hazards* refere-se ao pipeline **com controle de hazards** em hardware.",
        "",
    ])

    out_path = BASE_DIR / "metricas_tb.md"
    out_path.write_text("\n".join(rows), encoding="utf-8")
    print(f"[OK] Metricas TB salvas em {out_path}")


if __name__ == "__main__":
    main()
