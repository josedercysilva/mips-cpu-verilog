#!/usr/bin/env python3
"""Converte trace_raw.csv + fpga/sort_fpga_soc.{s,bin} em trace_fpga.json e trace_data.js."""

from __future__ import annotations

import csv
import json
from pathlib import Path
from typing import Dict, List, Tuple

BASE_DIR = Path(__file__).resolve().parent
FPGA_DIR = BASE_DIR.parent / "fpga"


def load_firmware_disasm() -> Tuple[Dict[int, dict], Dict[str, str], int, int]:
    """Extrai mapa word_idx -> {asm, label, hex} de fpga/sort_fpga_soc.{s,bin}."""
    asm_path = FPGA_DIR / "sort_fpga_soc.s"
    bin_path = FPGA_DIR / "sort_fpga_soc.bin"

    bin_lines = [ln.strip() for ln in bin_path.read_text(encoding="utf-8").splitlines() if ln.strip()]
    instr_by_word: Dict[int, dict] = {}
    asm_by_hex: Dict[str, str] = {"0x00000000": "nop (bolha / flush)"}
    sort_word = 16
    halt_word = 15

    word_idx = 0
    pending_labels: List[str] = []

    for raw_line in asm_path.read_text(encoding="utf-8").splitlines():
        code = raw_line.split("#", 1)[0].strip()
        if not code or code.startswith("."):
            continue
        while ":" in code:
            lbl, rest = code.split(":", 1)
            lbl_clean = lbl.strip()
            pending_labels.append(lbl_clean)
            if lbl_clean == "sort":
                sort_word = word_idx
            elif lbl_clean == "halt":
                halt_word = word_idx
            code = rest.strip()
        if not code:
            continue

        word_bits = bin_lines[word_idx] if word_idx < len(bin_lines) else "0" * 32
        hex_str = f"0x{int(word_bits, 2):08x}"
        label_str = ",".join(pending_labels)
        pending_labels = []

        instr_by_word[word_idx] = {
            "asm": code,
            "label": label_str,
            "hex": hex_str,
        }
        asm_by_hex.setdefault(hex_str, code)
        word_idx += 1

    return instr_by_word, asm_by_hex, sort_word, halt_word


def main() -> None:
    csv_path = BASE_DIR / "trace_raw.csv"
    json_out = BASE_DIR / "trace_fpga.json"
    js_out = BASE_DIR / "trace_data.js"

    instr_by_word, asm_by_hex, sort_word, halt_word = load_firmware_disasm()

    frames: List[dict] = []
    vec_events: List[dict] = []

    in_sort = False
    prev_vec = None
    sort_start_cycle = None
    done_cycle = None
    stalls = 0
    flushes = 0
    forwardings = 0
    sort_writes = 0
    sw3_val = 0

    with csv_path.open("r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            cycle = int(row["cycle"])
            bcd = int(row["bcd"])
            pc = row["pc"].lower()
            pc_int = int(pc, 16)
            word_idx = (pc_int >> 2) & 0xFF
            id_instr = row["id_instr"].lower()
            vec = [int(row[f"v{i}"]) for i in range(6)]
            hex_bytes = [int(row[f"hex{i}"], 16) for i in range(5, -1, -1)]
            ledr = int(row["ledr"], 16)
            ram_wr = int(row["ram_wr"])
            wr_addr = int(row["wr_addr"], 16)
            wr_val = int(row["wr_val"])
            stall = int(row["stall"])
            if_id_flush = int(row["if_id_flush"])
            id_ex_flush = int(row["id_ex_flush"])
            fwd_a = int(row["fwd_a"])
            fwd_b = int(row["fwd_b"])
            done = int(row["done"])
            sw3_val = int(row["sw3"])

            if word_idx == sort_word and not in_sort:
                in_sort = True
                sort_start_cycle = cycle

            if done == 1 and done_cycle is None:
                done_cycle = cycle

            if not done:
                stalls += stall
                flushes += if_id_flush
                if fwd_a != 0:
                    forwardings += 1
                if fwd_b != 0:
                    forwardings += 1

            is_vec_wr = ram_wr == 1 and (wr_addr % 4 == 0) and (0 <= wr_addr // 4 < 6)
            wr_idx = (wr_addr // 4) if is_vec_wr else -1

            vec_changed = prev_vec is not None and vec != prev_vec
            if vec_changed or (cycle == 0):
                phase = "sort" if in_sort else "init"
                changed_idx = -1
                changed_val = None
                if prev_vec is not None:
                    for idx_c in range(6):
                        if vec[idx_c] != prev_vec[idx_c]:
                            changed_idx = idx_c
                            changed_val = vec[idx_c]
                            break
                vec_events.append({
                    "cycle": cycle,
                    "phase": phase,
                    "vector": vec,
                    "wr_idx": changed_idx,
                    "wr_val": changed_val,
                })

            if in_sort and is_vec_wr:
                sort_writes += 1

            prev_vec = vec

            pc_info = instr_by_word.get(word_idx, {"asm": "nop", "label": ""})
            id_asm = asm_by_hex.get(id_instr, id_instr)

            frames.append({
                "cycle": cycle,
                "bcd": bcd,
                "pc": pc,
                "if_asm": pc_info["asm"],
                "if_label": pc_info["label"],
                "id_instr": id_instr,
                "id_asm": id_asm,
                "hex": hex_bytes,
                "vec": vec,
                "ledr": ledr,
                "ram_wr": ram_wr,
                "wr_idx": wr_idx,
                "wr_val": wr_val,
                "stall": stall,
                "if_id_flush": if_id_flush,
                "id_ex_flush": id_ex_flush,
                "fwd_a": fwd_a,
                "fwd_b": fwd_b,
                "done": done,
                "in_sort": in_sort,
                "vec_changed": vec_changed,
            })

    initial_vector = frames[0]["vec"] if frames else [0] * 6
    sorted_vector = frames[-1]["vec"] if frames else [0] * 6
    bcd_cycles = frames[-1]["bcd"] if frames else 0
    total_cycles = done_cycle if done_cycle is not None else len(frames)
    sort_cycles = (
        (done_cycle - sort_start_cycle)
        if (done_cycle is not None and sort_start_cycle is not None)
        else total_cycles
    )

    payload = {
        "meta": {
            "board": "Terasic DE10-Lite (Intel MAX 10 10M50DAF484C7G)",
            "rtl_source": "fpga/de10_lite_top.v + fpga/sort_fpga_soc.bin",
            "sw3_mode": "LFSR (SW[3]=1)" if sw3_val else "Padrão/Custom (SW[3]=0)",
            "initial_vector": initial_vector,
            "sorted_vector": sorted_vector,
            "halt_pc": f"0x{halt_word * 4:08x}",
            "sort_pc": f"0x{sort_word * 4:08x}",
            "total_cycles": total_cycles,
            "bcd_cycles": bcd_cycles,
            "sort_cycles": sort_cycles,
            "swaps": sort_writes // 2,
            "sort_writes": sort_writes,
            "stalls": stalls,
            "flushes": flushes,
            "forwardings": forwardings,
        },
        "vec_events": vec_events,
        "frames": frames,
    }

    json_text = json.dumps(payload, indent=2, ensure_ascii=False)
    json_out.write_text(json_text + "\n", encoding="utf-8")
    js_out.write_text(f"window.MIPS_FPGA_TRACE = {json_text};\n", encoding="utf-8")

    print(
        f"[OK] Trace gerado: {len(frames)} frames | BCD={bcd_cycles} ciclos | swaps={sort_writes // 2} | "
        f"stalls={stalls} | flushes={flushes} | forwardings={forwardings}"
    )


if __name__ == "__main__":
    main()
