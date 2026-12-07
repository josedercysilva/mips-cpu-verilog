#!/usr/bin/env python3
"""Montador do firmware bare-metal sort_fpga_soc para o SoC com MMIO (0x3E0..0x3F4).

Gera:
  - fpga/sort_fpga_soc.s   (Assembly MIPS sem NOPs artificiais)
  - fpga/sort_fpga_soc.bin (Binario 32 bits para $readmemb)
"""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List, Tuple

BASE_DIR = Path(__file__).resolve().parent
MMIO_BASE = 0x03E0          # 992 decimal
TEXT_BASE_WORD = 0x00100000 # Base .text 0x00400000 do MARS 4.5 (>> 2)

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
    "$sp": 29, "$29": 29,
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


def build_assembly_lines() -> List[str]:
    lines: List[str] = [
        "# Firmware bare-metal MMIO para DE10-Lite SoC (16 instrucoes, sem NOPs)",
        ".set noreorder",
        ".text",
        ".global main",
        "",
        "main:",
    ]
    for idx in range(6):
        mmio_off = MMIO_BASE + idx * 4
        ram_off = idx * 4
        lines.append(f"    lw $t0, {mmio_off}($zero)     # le v[{idx}] do LFSR/padrao via MMIO")
        lines.append(f"    sw $t0, {ram_off}($zero)      # grava em ram[{idx}]")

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


def assemble(lines: List[str]) -> Tuple[List[str], Dict[str, int]]:
    labels: Dict[str, int] = {}
    instructions: List[Tuple[int, List[str]]] = []
    word_idx = 0

    for raw_line in lines:
        code = raw_line.split("#", 1)[0].strip()
        if not code or code.startswith("."):
            continue
        while ":" in code:
            lbl, rest = code.split(":", 1)
            labels[lbl.strip()] = word_idx
            code = rest.strip()
        if not code:
            continue
        parts = code.replace(",", " ").split()
        instructions.append((word_idx, [parts[0].lower(), *parts[1:]]))
        word_idx += 1

    bin_lines: List[str] = []
    for widx, tokens in instructions:
        mnem, args = tokens[0], tokens[1:]
        if mnem in R_FUNCT:
            funct = R_FUNCT[mnem]
            if mnem == "sll":
                word = encode_r(0, reg_num(args[1]), reg_num(args[0]), int(args[2], 0), funct)
            elif mnem == "jr":
                word = encode_r(reg_num(args[0]), 0, 0, 0, funct)
            else:
                word = encode_r(reg_num(args[1]), reg_num(args[2]), reg_num(args[0]), 0, funct)
        elif mnem in I_OPCODE:
            opcode = I_OPCODE[mnem]
            if mnem in ("lw", "sw"):
                rt = reg_num(args[0])
                off_str, base_str = args[1].split("(")
                rs = reg_num(base_str.rstrip(")"))
                word = encode_i(opcode, rs, rt, int(off_str, 0))
            elif mnem in ("beq", "bne"):
                imm = labels[args[2]] - (widx + 1)
                word = encode_i(opcode, reg_num(args[0]), reg_num(args[1]), imm)
            else:
                word = encode_i(opcode, reg_num(args[1]), reg_num(args[0]), int(args[2], 0))
        elif mnem in J_OPCODE:
            word = encode_j(J_OPCODE[mnem], TEXT_BASE_WORD + labels[args[0]])
        else:
            raise ValueError(f"Instrucao fora das 16 suportadas: {mnem}")
        bin_lines.append(f"{word:032b}")

    return bin_lines, labels


def main() -> None:
    asm_lines = build_assembly_lines()
    bin_lines, labels = assemble(asm_lines)
    (BASE_DIR / "sort_fpga_soc.s").write_text("\n".join(asm_lines), encoding="utf-8")
    (BASE_DIR / "sort_fpga_soc.bin").write_text("\n".join(bin_lines) + "\n", encoding="utf-8")
    print(
        f"[OK] sort_fpga_soc (.s/.bin): {len(bin_lines)} instrucoes | "
        f"base=0x00400000 (MARS) | halt_word={labels['halt']} | sort_word={labels['sort']}"
    )


if __name__ == "__main__":
    main()
