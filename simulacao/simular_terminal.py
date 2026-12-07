#!/usr/bin/env python3
"""Animador de terminal da Terasic DE10-Lite a partir de trace_fpga.json."""

from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path
from typing import List

BASE_DIR = Path(__file__).resolve().parent


def render_7seg_rows(hex_bytes: List[int]) -> List[str]:
    """Desenha 6 displays de 7 segmentos lado a lado em 5 linhas ASCII."""
    rows = ["", "", "", "", ""]
    for byte_val in hex_bytes:
        # ativo-baixo: bit=0 significa segmento aceso
        a = ((byte_val >> 0) & 1) == 0
        b = ((byte_val >> 1) & 1) == 0
        c = ((byte_val >> 2) & 1) == 0
        d = ((byte_val >> 3) & 1) == 0
        e = ((byte_val >> 4) & 1) == 0
        f = ((byte_val >> 5) & 1) == 0
        g = ((byte_val >> 6) & 1) == 0
        dp = ((byte_val >> 7) & 1) == 0

        r0 = ("  ---  " if a else "       ") + "  "
        r1 = f" {'|' if f else ' '}   {'|' if b else ' '} " + "  "
        r2 = ("  ---  " if g else "       ") + "  "
        r3 = f" {'|' if e else ' '}   {'|' if c else ' '} " + "  "
        r4 = ("  ---  " if d else "       ") + ("* " if dp else "  ")

        rows[0] += r0
        rows[1] += r1
        rows[2] += r2
        rows[3] += r3
        rows[4] += r4
    return rows


def led_bar(ledr: int) -> str:
    bits = []
    for b in range(9, -1, -1):
        bits.append("●" if ((ledr >> b) & 1) else "·")
    return " ".join(bits)


def print_summary(data: dict) -> None:
    meta = data["meta"]
    events = data["vec_events"]
    print("=========================================================================")
    print(f"  RESUMO DA SIMULACAO DE10-LITE — {meta['board']}")
    if meta.get("sw3_mode"):
        print(f"  Origem: {meta['sw3_mode']} | RTL: {meta.get('rtl_source', 'fpga/de10_lite_top.v')}")
    print(f"  Inicial: {meta['initial_vector']}  ->  Final: {meta['sorted_vector']}")
    print(
        f"  Ciclos BCD: {meta.get('bcd_cycles', meta['total_cycles'])} | Sort: {meta['sort_cycles']} | "
        f"Swaps: {meta['swaps']} | Stalls: {meta['stalls']} | "
        f"Flushes: {meta['flushes']} | Fwd: {meta['forwardings']}"
    )
    print("=========================================================================")
    print(f"  {'Ciclo':>5}  {'Fase':<6}  {'HEX5..HEX0 (Vetor)':<23}  Evento")
    print("  " + "-" * 67)
    for ev in events:
        vec_str = "  ".join(str(x) for x in ev["vector"])
        if ev["wr_idx"] >= 0:
            desc = f"sw -> ram[{ev['wr_idx']}] = {ev['wr_val']}"
        else:
            desc = "estado inicial"
        print(f"  {ev['cycle']:>5}  {ev['phase']:<6}  [ {vec_str} ]     {desc}")
    print("=========================================================================")


def animate(data: dict, fps: float, swaps_only: bool, step: bool) -> None:
    frames = data["frames"]
    meta = data["meta"]
    delay = 1.0 / max(fps, 0.5)

    if not sys.stdout.isatty():
        print_summary(data)
        return

    sys.stdout.write("\033[2J\033[H")
    for f in frames:
        sys.stdout.write("\033[H")
        rows = render_7seg_rows(f["hex"])
        print("======================================================================")
        print(f"  TERASIC DE10-LITE (AO VIVO) | Ciclo {f['cycle']:>3}/{meta['total_cycles']} | PC={f['pc']}")
        print("======================================================================")
        print("   HEX5     HEX4     HEX3     HEX2     HEX1     HEX0")
        for r in rows:
            print(" " + r)
        print(f"\n  LEDR[9..0]: [ {led_bar(f['ledr'])} ]  (9:DONE 8:RAM_WR 7:STALL 6:FLUSH)")
        print(f"  IF: {f['if_asm']:<28} | ID: {f['id_asm']:<28}")
        print(
            f"  Hazards: STALL={f['stall']}  IF_FLUSH={f['if_id_flush']}  "
            f"EX_FLUSH={f['id_ex_flush']}  FWD_A={f['fwd_a']:02b}  FWD_B={f['fwd_b']:02b}"
        )
        print("======================================================================")
        sys.stdout.flush()

        if step:
            input("  [Enter] proximo ciclo (Ctrl+C para sair)...")
        elif swaps_only and f["vec_changed"]:
            time.sleep(max(delay * 5.0, 0.35))
        else:
            time.sleep(delay)


def main() -> None:
    parser = argparse.ArgumentParser(description="Animador de terminal da DE10-Lite.")
    parser.add_argument("--fps", type=float, default=12.0, help="Quadros por segundo (padrao: 12)")
    parser.add_argument("--swaps-only", action="store_true", help="Pausa mais tempo em cada troca do vetor")
    parser.add_argument("--step", action="store_true", help="Avanca 1 ciclo por Enter")
    parser.add_argument("--summary", action="store_true", help="Imprime apenas o resumo das transicoes")
    args = parser.parse_args()

    trace_path = BASE_DIR / "trace_fpga.json"
    if not trace_path.exists():
        raise SystemExit("Erro: trace_fpga.json nao encontrado. Execute rodar_simulacao.sh antes.")

    data = json.loads(trace_path.read_text(encoding="utf-8"))
    if args.summary:
        print_summary(data)
    else:
        try:
            animate(data, fps=args.fps, swaps_only=args.swaps_only, step=args.step)
        except KeyboardInterrupt:
            print("\n[Interrompido pelo usuario]")


if __name__ == "__main__":
    main()
