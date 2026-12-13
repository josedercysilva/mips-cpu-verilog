#!/usr/bin/env python3
"""Executa síntese Quartus do pipeline sem hazards e gera pipeline_sem_hazard/metricas_quartus.md."""

from __future__ import annotations

import argparse
import re
import subprocess
from pathlib import Path
from typing import Dict, Optional

BASE_DIR = Path(__file__).resolve().parent
ROOT_DIR = BASE_DIR.parent
QUARTUS_DIR = BASE_DIR / "quartus"
QUARTUS_ENV = ROOT_DIR / "scripts" / "quartus_env.sh"
REVISION = "mips_pipeline_no_hazard"


def _read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace") if path.is_file() else ""


def _parse_fit_summary(path: Path) -> Dict[str, str]:
    data: Dict[str, str] = {}
    for line in _read_text(path).splitlines():
        if ":" in line:
            k, v = line.split(":", 1)
            data[k.strip()] = v.strip()
    return data


def _parse_sta(path: Path) -> Tuple[Optional[float], Optional[str]]:
    text = _read_text(path)
    if not text:
        return None, None
    fmax_vals = [float(m.group(1)) for m in re.finditer(r";\s*([0-9]+(?:\.[0-9]+)?)\s*MHz\s*;\s*[0-9]+(?:\.[0-9]+)?\s*MHz\s*;", text)]
    worst_fmax = min(fmax_vals) if fmax_vals else None
    slack_m = re.search(r";\s*Setup\s*;\s*([-+]?[0-9]+(?:\.[0-9]+)?)\s*;", text)
    if not slack_m:
        slack_m = re.search(r"Slack\s*:\s*([-+]?[0-9]+(?:\.[0-9]+)?)", text)
    slack = f"{slack_m.group(1)} ns" if slack_m else None
    return worst_fmax, slack


def collect_revision(label: str, out_dir: Path, rev: str) -> Dict[str, str]:
    fit_path = out_dir / f"{rev}.fit.summary"
    sta_path = out_dir / f"{rev}.sta.rpt"
    if not fit_path.is_file():
        return {"label": label, "status": "Não compilado", "les": "N/A", "luts": "N/A", "regs": "N/A", "fmax": "N/A", "slack": "N/A"}
    fit = _parse_fit_summary(fit_path)
    fmax, slack = _parse_sta(sta_path)
    return {
        "label": label,
        "status": fit.get("Fitter Status", "OK"),
        "les": fit.get("Total logic elements", "N/A"),
        "luts": fit.get("Total combinational functions", "N/A"),
        "regs": fit.get("Total registers", fit.get("Dedicated logic registers", "N/A")),
        "fmax": f"{fmax:.2f} MHz" if fmax is not None else "N/A",
        "slack": slack or "N/A",
    }


def run_quartus_flow() -> None:
    subprocess.run(["python3", "montar_sem_hazard.py"], cwd=BASE_DIR, check=True)
    for tool in ("quartus_map", "quartus_fit", "quartus_sta"):
        subprocess.run([str(QUARTUS_ENV), tool, REVISION], cwd=QUARTUS_DIR, check=True)


def main() -> None:
    parser = argparse.ArgumentParser(description="Métricas Quartus para o pipeline sem controle de hazards.")
    parser.add_argument("--parse-only", action="store_true", help="Apenas lê relatórios existentes sem rodar o Quartus.")
    args = parser.parse_args()

    if not args.parse_only:
        run_quartus_flow()

    entries = [
        collect_revision("Monociclo", ROOT_DIR / "monociclo" / "quartus" / "output_files", "mips_monociclo"),
        collect_revision("Pipeline c/ Hazards", ROOT_DIR / "quartus" / "output_files", "mips_pipeline"),
        collect_revision("Pipeline s/ Hazards", QUARTUS_DIR / "output_files", REVISION),
    ]

    lines = [
        "# Métricas de Síntese Quartus Prime — Pipeline Sem Controle de Hazards",
        "",
        "Gerado automaticamente por `pipeline_sem_hazard/metricas_quartus.py` (FPGA Intel MAX 10 `10M50DAF484C7G`, alvo 50 MHz).",
        "",
        "| Arquitetura | Status | Logic Elements (LEs) | LUTs Comb. | Registradores | $F_{\\max}$ (Slow) | Setup Slack (50 MHz) |",
        "| :--- | :---: | :---: | :---: | :---: | :---: | :---: |",
    ]
    for e in entries:
        lines.append(f"| **{e['label']}** | {e['status']} | {e['les']} | {e['luts']} | {e['regs']} | {e['fmax']} | {e['slack']} |")

    lines.extend([
        "",
        "> **Nota:** *Pipeline s/ Hazards* refere-se ao pipeline **sem controle de hazards** em hardware; *Pipeline c/ Hazards* refere-se ao pipeline **com controle de hazards** em hardware.",
        "",
    ])
    out_path = BASE_DIR / "metricas_quartus.md"
    out_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"[OK] Metricas Quartus salvas em {out_path}")


if __name__ == "__main__":
    main()
