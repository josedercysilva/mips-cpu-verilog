#!/usr/bin/env python3
"""Montador e gerador do firmware bare-metal sort_fpga para a placa DE10-Lite.

Gera:
  - notas/simulacao/sort_fpga.s   (Assembly MIPS sem NOPs artificiais)
  - notas/simulacao/sort_fpga.bin (Binario 32 bits para $readmemb)
  - notas/simulacao/disasm_map.json (Mapa PC -> instrucao/rotulo)
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Dict, List, Tuple

BASE_DIR = Path(__file__).resolve().parent
DEFAULT_VECTOR = [9, 5, 8, 2, 7, 1]

REGS: Dict[str, int] = {
    "$zero": 0, "$0": 0,
    "$at": 1, "$1": 1,
    "$v0": 2, "$2": 2, "$v1": 3, "$3": 3,
    "$a0": 4, "$4": 4, "$a1": 5, "$5": 5, "$a2": 6, "$6": 6, "$a3": 7, "$7": 7,
    "$t0": 8, "$8": 8, "$t1": 9, "$9": 9, "$t2": 10, "$10": 10, "$t3": 11, "$11": 11,
    "$t4": 12, "$12": 12, "$t5": 13, "$13": 13, "$t6": 14, "$14": 14, "$t7": 15, "$15": 15,
    "$s0": 16, "$16": 16, "$s1": 17, "$17": 17, "$s2": 18, "$18": 18, "$s3": 19, "$19": 19,
    "$s4": 20, "$20": 20, "$s5": 21, "$21": 21, "$s6": 22, "$22": 22, "$s7": 23, "$23": 23,
    "$t8": 24, "$24": 24, "$t9": 25, "$25": 25,
    "$k0": 26, "$26": 26, "$k1": 27, "$27": 27,
    "$gp": 28, "$28": 28,
    "$sp": 29, "$29": 29,
    "$fp": 30, "$30": 30,
    "$ra": 31, "$31": 31,
}

R_FUNCT: Dict[str, int] = {
    "sll": 0x00,
    "jr": 0x08,
    "add": 0x20,
    "sub": 0x22,
    "and": 0x24,
    "or": 0x25,
    "nor": 0x27,
    "slt": 0x2A,
}

I_OPCODE: Dict[str, int] = {
    "beq": 0x04,
    "bne": 0x05,
    "addi": 0x08,
    "slti": 0x0A,
    "lw": 0x23,
    "sw": 0x2B,
}

J_OPCODE: Dict[str, int] = {
    "j": 0x02,
    "jal": 0x03,
}


def parse_vector(argv: List[str]) -> List[int]:
    if not argv:
        return list(DEFAULT_VECTOR)
    if len(argv) != 6:
        raise SystemExit(
            f"Uso: {Path(sys.argv[0]).name} [d0 d1 d2 d3 d4 d5] (6 digitos de 0 a 9)"
        )
    vec: List[int] = []
    for raw in argv:
        try:
            val = int(raw, 10)
        except ValueError as exc:
            raise SystemExit(f"Valor invalido '{raw}': informe inteiros de 0 a 9.") from exc
        if not 0 <= val <= 9:
            raise SystemExit(f"Valor fora do intervalo 0..9: {val}")
        vec.append(val)
    return vec


def build_assembly_lines(vec: List[int]) -> List[str]:
    lines: List[str] = [
        "# Firmware bare-metal para DE10-Lite (6 digitos de 0 a 9, sem NOPs)",
        ".set noreorder",
        ".text",
        ".global main",
        "",
        "main:",
    ]
    for idx, val in enumerate(vec):
        byte_off = idx * 4
        lines.append(f"    addi $t0, $zero, {val}      # v[{idx}] = {val}")
        lines.append(f"    sw $t0, {byte_off}($zero)     # ram[{idx}] <- {val}")

    lines.extend([
        "    addi $a0, $zero, 0      # $a0 = base do vetor (0x00)",
        "    addi $a1, $zero, 6      # $a1 = n (6 elementos)",
        "    jal sort                # chama sort(v, 6)",
        "",
        "halt:",
        "    j halt                  # estaciona apos ordenar",
        "",
        "sort:",
        "    addi $sp, $sp, -20",
        "    sw $ra, 16($sp)",
        "    sw $s3, 12($sp)",
        "    sw $s2, 8($sp)",
        "    sw $s1, 4($sp)",
        "    sw $s0, 0($sp)",
        "    add $s2, $a0, $zero     # $s2 = v",
        "    add $s3, $a1, $zero     # $s3 = n",
        "    add $s0, $zero, $zero   # i = 0",
        "",
        "for1tst:",
        "    slt $t0, $s0, $s3       # i < n ?",
        "    beq $t0, $zero, exit1",
        "    addi $s1, $s0, -1       # j = i - 1",
        "",
        "for2tst:",
        "    slti $t0, $s1, 0        # j < 0 ?",
        "    bne $t0, $zero, exit2",
        "    sll $t1, $s1, 2         # $t1 = j * 4",
        "    add $t2, $s2, $t1       # $t2 = &v[j]",
        "    lw $t3, 0($t2)          # $t3 = v[j]",
        "    lw $t4, 4($t2)          # $t4 = v[j+1]",
        "    slt $t0, $t4, $t3       # v[j+1] < v[j] ?",
        "    beq $t0, $zero, exit2",
        "    add $a0, $s2, $zero",
        "    add $a1, $s1, $zero",
        "    jal swap",
        "    addi $s1, $s1, -1       # j -= 1",
        "    j for2tst",
        "",
        "exit2:",
        "    addi $s0, $s0, 1        # i += 1",
        "    j for1tst",
        "",
        "exit1:",
        "    lw $s0, 0($sp)",
        "    lw $s1, 4($sp)",
        "    lw $s2, 8($sp)",
        "    lw $s3, 12($sp)",
        "    lw $ra, 16($sp)",
        "    addi $sp, $sp, 20",
        "    jr $ra",
        "",
        "swap:",
        "    sll $t0, $a1, 2         # $t0 = k * 4",
        "    add $t0, $a0, $t0       # $t0 = &v[k]",
        "    lw $t1, 0($t0)          # temp = v[k]",
        "    lw $t2, 4($t0)          # $t2 = v[k+1]",
        "    sw $t2, 0($t0)          # v[k] = v[k+1]",
        "    sw $t1, 4($t0)          # v[k+1] = temp",
        "    jr $ra",
        "",
    ])
    return lines


def reg_num(token: str) -> int:
    key = token.strip()
    if key not in REGS:
        raise ValueError(f"Registrador desconhecido: {key}")
    return REGS[key]


def parse_imm(token: str) -> int:
    return int(token.strip(), 0)


def encode_r(rs: int, rt: int, rd: int, shamt: int, funct: int) -> int:
    return (
        ((0 & 0x3F) << 26)
        | ((rs & 0x1F) << 21)
        | ((rt & 0x1F) << 16)
        | ((rd & 0x1F) << 11)
        | ((shamt & 0x1F) << 6)
        | (funct & 0x3F)
    )


def encode_i(opcode: int, rs: int, rt: int, imm: int) -> int:
    return (
        ((opcode & 0x3F) << 26)
        | ((rs & 0x1F) << 21)
        | ((rt & 0x1F) << 16)
        | (imm & 0xFFFF)
    )


def encode_j(opcode: int, target_word: int) -> int:
    return ((opcode & 0x3F) << 26) | (target_word & 0x03FFFFFF)


def assemble(lines: List[str]) -> Tuple[List[str], Dict[str, dict], Dict[str, str]]:
    labels: Dict[str, int] = {}
    instructions: List[Tuple[int, str, List[str]]] = []

    word_idx = 0
    pending_labels: List[str] = []

    for raw_line in lines:
        code = raw_line.split("#", 1)[0].strip()
        if not code or code.startswith("."):
            continue
        while ":" in code:
            lbl, rest = code.split(":", 1)
            lbl_name = lbl.strip()
            labels[lbl_name] = word_idx
            pending_labels.append(lbl_name)
            code = rest.strip()
        if not code:
            continue

        parts = code.replace(",", " ").split()
        mnem = parts[0].lower()
        args = parts[1:]
        instructions.append((word_idx, code, [mnem, *args, *([f"@{','.join(pending_labels)}"] if pending_labels else [])]))
        pending_labels.clear()
        word_idx += 1

    bin_lines: List[str] = []
    disasm: Dict[str, dict] = {}

    for widx, clean_text, tokens in instructions:
        lbl_tag = ""
        if tokens[-1].startswith("@"):
            lbl_tag = tokens.pop()[1:]
        mnem = tokens[0]
        args = tokens[1:]

        if mnem in R_FUNCT:
            funct = R_FUNCT[mnem]
            if mnem == "sll":
                rd = reg_num(args[0])
                rt = reg_num(args[1])
                shamt = parse_imm(args[2])
                word = encode_r(0, rt, rd, shamt, funct)
            elif mnem == "jr":
                rs = reg_num(args[0])
                word = encode_r(rs, 0, 0, 0, funct)
            else:
                rd = reg_num(args[0])
                rs = reg_num(args[1])
                rt = reg_num(args[2])
                word = encode_r(rs, rt, rd, 0, funct)
        elif mnem in I_OPCODE:
            opcode = I_OPCODE[mnem]
            if mnem in ("lw", "sw"):
                rt = reg_num(args[0])
                off_str, base_str = args[1].split("(")
                rs = reg_num(base_str.rstrip(")"))
                imm = parse_imm(off_str)
                word = encode_i(opcode, rs, rt, imm)
            elif mnem in ("beq", "bne"):
                rs = reg_num(args[0])
                rt = reg_num(args[1])
                target_lbl = args[2]
                if target_lbl not in labels:
                    raise ValueError(f"Rotulo desconhecido: {target_lbl}")
                imm = labels[target_lbl] - (widx + 1)
                word = encode_i(opcode, rs, rt, imm)
            else:
                rt = reg_num(args[0])
                rs = reg_num(args[1])
                imm = parse_imm(args[2])
                word = encode_i(opcode, rs, rt, imm)
        elif mnem in J_OPCODE:
            opcode = J_OPCODE[mnem]
            target_lbl = args[0]
            if target_lbl not in labels:
                raise ValueError(f"Rotulo desconhecido: {target_lbl}")
            word = encode_j(opcode, labels[target_lbl])
        else:
            raise ValueError(f"Instrucao fora das 16 suportadas: {mnem}")

        pc_hex = f"0x{widx * 4:08x}"
        bin_lines.append(f"{word:032b}")
        disasm[pc_hex] = {
            "word_index": widx,
            "hex": f"0x{word:08x}",
            "asm": clean_text,
            "label": lbl_tag,
        }

    meta = {
        "halt_pc": f"0x{labels['halt'] * 4:08x}",
        "sort_pc": f"0x{labels['sort'] * 4:08x}",
        "swap_pc": f"0x{labels['swap'] * 4:08x}",
    }
    return bin_lines, disasm, meta


def main() -> None:
    vec = parse_vector(sys.argv[1:])
    asm_lines = build_assembly_lines(vec)
    bin_lines, disasm, meta = assemble(asm_lines)

    s_path = BASE_DIR / "sort_fpga.s"
    bin_path = BASE_DIR / "sort_fpga.bin"
    map_path = BASE_DIR / "disasm_map.json"

    s_path.write_text("\n".join(asm_lines), encoding="utf-8")
    bin_path.write_text("\n".join(bin_lines) + "\n", encoding="utf-8")
    map_path.write_text(
        json.dumps(
            {
                "initial_vector": vec,
                "sorted_vector": sorted(vec),
                "halt_pc": meta["halt_pc"],
                "sort_pc": meta["sort_pc"],
                "swap_pc": meta["swap_pc"],
                "instructions": disasm,
            },
            indent=2,
            ensure_ascii=False,
        )
        + "\n",
        encoding="utf-8",
    )

    print(
        f"[OK] Gerado sort_fpga (.s/.bin) com {len(bin_lines)} instrucoes | "
        f"vetor={vec} | halt_pc={meta['halt_pc']} | sort_pc={meta['sort_pc']}"
    )


if __name__ == "__main__":
    main()
