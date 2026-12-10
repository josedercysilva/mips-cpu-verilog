#!/usr/bin/env python3
"""Montador das variantes sort_nops e sort_reordenado para o pipeline sem hazard."""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List, Tuple

BASE_DIR = Path(__file__).resolve().parent
TEXT_BASE_WORD = 0

REGS: Dict[str, int] = {
    "$zero": 0, "$0": 0, "$at": 1, "$1": 1,
    "$v0": 2, "$2": 2, "$v1": 3, "$3": 3,
    "$a0": 4, "$4": 4, "$a1": 5, "$5": 5, "$a2": 6, "$6": 6, "$a3": 7, "$7": 7,
    "$t0": 8, "$8": 8, "$t1": 9, "$9": 9, "$t2": 10, "$10": 10, "$t3": 11, "$11": 11,
    "$t4": 12, "$12": 12, "$t5": 13, "$13": 13, "$t6": 14, "$14": 14, "$t7": 15, "$15": 15,
    "$s0": 16, "$16": 16, "$s1": 17, "$17": 17, "$s2": 18, "$18": 18, "$s3": 19, "$19": 19,
    "$s4": 20, "$20": 20, "$s5": 21, "$21": 21, "$s6": 22, "$22": 22, "$s7": 23, "$23": 23,
    "$t8": 24, "$24": 24, "$t9": 25, "$25": 25,
    "$sp": 29, "$29": 29, "$ra": 31, "$31": 31,
}

R_FUNCT = {"sll": 0x00, "jr": 0x08, "add": 0x20, "sub": 0x22, "and": 0x24, "or": 0x25, "nor": 0x27, "slt": 0x2A}
I_OPCODE = {"beq": 0x04, "bne": 0x05, "addi": 0x08, "slti": 0x0A, "lw": 0x23, "sw": 0x2B}
J_OPCODE = {"j": 0x02, "jal": 0x03}

SORT_NOPS = """# Bubble Sort adaptado com insercao mecanica de NOPs (sem reordenacao)
.set noreorder
.text
.global sort

sort:
    addi $sp, $sp, -20
    nop
    nop
    nop
    sw $ra, 16($sp)
    sw $s3, 12($sp)
    sw $s2, 8($sp)
    sw $s1, 4($sp)
    sw $s0, 0($sp)
    add $s2, $a0, $zero
    add $s3, $a1, $zero
    add $s0, $zero, $zero
    nop
    nop
    nop

for1tst:
    slt $t0, $s0, $s3
    nop
    nop
    nop
    beq $t0, $zero, exit1
    nop
    nop
    addi $s1, $s0, -1
    nop
    nop
    nop

for2tst:
    slti $t0, $s1, 0
    nop
    nop
    nop
    bne $t0, $zero, exit2
    nop
    nop
    sll $t1, $s1, 2
    nop
    nop
    nop
    add $t2, $s2, $t1
    nop
    nop
    nop
    lw $t3, 0($t2)
    lw $t4, 4($t2)
    nop
    nop
    nop
    slt $t0, $t4, $t3
    nop
    nop
    nop
    beq $t0, $zero, exit2
    nop
    nop
    add $a0, $s2, $zero
    add $a1, $s1, $zero
    nop
    nop
    nop
    jal swap
    nop
    addi $s1, $s1, -1
    nop
    j for2tst
    nop

exit2:
    addi $s0, $s0, 1
    nop
    j for1tst
    nop

exit1:
    lw $s0, 0($sp)
    lw $s1, 4($sp)
    lw $s2, 8($sp)
    lw $s3, 12($sp)
    lw $ra, 16($sp)
    addi $sp, $sp, 20
    nop
    nop
    jr $ra
    nop
    nop

swap:
    sll $t0, $a1, 2
    nop
    nop
    nop
    add $t0, $a0, $t0
    nop
    nop
    nop
    lw $t1, 0($t0)
    lw $t2, 4($t0)
    nop
    nop
    nop
    sw $t2, 0($t0)
    sw $t1, 4($t0)
    jr $ra
    nop
    nop
"""

SORT_REORDENADO = """# Bubble Sort reordenado para reduzir NOPs no pipeline sem hazard
.set noreorder
.text
.global sort

sort:
    addi $sp, $sp, -20
    add $s2, $a0, $zero
    add $s3, $a1, $zero
    add $s0, $zero, $zero
    sw $ra, 16($sp)
    sw $s3, 12($sp)
    sw $s2, 8($sp)
    sw $s1, 4($sp)
    sw $s0, 0($sp)

for1tst:
    slt $t0, $s0, $s3
    nop
    nop
    nop
    beq $t0, $zero, exit1
    nop
    nop
    addi $s1, $s0, -1
    nop
    nop
    nop

for2tst:
    slti $t0, $s1, 0
    nop
    nop
    nop
    bne $t0, $zero, exit2
    nop
    nop
    sll $t1, $s1, 2
    add $a0, $s2, $zero
    add $a1, $s1, $zero
    nop
    add $t2, $s2, $t1
    nop
    nop
    nop
    lw $t3, 0($t2)
    lw $t4, 4($t2)
    nop
    nop
    nop
    slt $t0, $t4, $t3
    nop
    nop
    nop
    beq $t0, $zero, exit2
    nop
    nop
    jal swap
    nop
    addi $s1, $s1, -1
    nop
    j for2tst
    nop

exit2:
    addi $s0, $s0, 1
    nop
    j for1tst
    nop

exit1:
    lw $ra, 16($sp)
    lw $s0, 0($sp)
    lw $s1, 4($sp)
    lw $s2, 8($sp)
    lw $s3, 12($sp)
    addi $sp, $sp, 20
    jr $ra
    nop
    nop

swap:
    sll $t0, $a1, 2
    nop
    nop
    nop
    add $t0, $a0, $t0
    nop
    nop
    nop
    lw $t1, 0($t0)
    lw $t2, 4($t0)
    nop
    nop
    nop
    sw $t2, 0($t0)
    sw $t1, 4($t0)
    jr $ra
    nop
    nop
"""


def reg_num(token: str) -> int:
    key = token.strip()
    if key not in REGS:
        raise ValueError(f"Registrador desconhecido: {key}")
    return REGS[key]


def encode_r(rs: int, rt: int, rd: int, shamt: int, funct: int) -> int:
    return ((rs & 0x1F) << 21) | ((rt & 0x1F) << 16) | ((rd & 0x1F) << 11) | ((shamt & 0x1F) << 6) | (funct & 0x3F)


def encode_i(opcode: int, rs: int, rt: int, imm: int) -> int:
    return ((opcode & 0x3F) << 26) | ((rs & 0x1F) << 21) | ((rt & 0x1F) << 16) | (imm & 0xFFFF)


def encode_j(opcode: int, target_word: int) -> int:
    return ((opcode & 0x3F) << 26) | (target_word & 0x03FFFFFF)


def assemble(text: str) -> Tuple[List[str], int, int]:
    labels: Dict[str, int] = {}
    instructions: List[Tuple[int, List[str]]] = []
    word_idx = 0
    nop_count = 0

    for raw_line in text.splitlines():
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
        mnem = parts[0].lower()
        if mnem == "nop":
            nop_count += 1
        instructions.append((word_idx, [mnem, *parts[1:]]))
        word_idx += 1

    bin_lines: List[str] = []
    for widx, tokens in instructions:
        mnem, args = tokens[0], tokens[1:]
        if mnem == "nop":
            word = 0
        elif mnem in R_FUNCT:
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

    return bin_lines, len(instructions), nop_count


def main() -> None:
    for name, src in (("sort_nops", SORT_NOPS), ("sort_reordenado", SORT_REORDENADO)):
        bin_lines, total, nops = assemble(src)
        assert total <= 256, f"{name} excede MEM_DEPTH=256 ({total})"
        (BASE_DIR / f"{name}.s").write_text(src, encoding="utf-8")
        (BASE_DIR / f"{name}.bin").write_text("\n".join(bin_lines) + "\n", encoding="utf-8")
        print(f"[OK] {name}: {total} instrucoes ({nops} NOPs, {total - nops} uteis)")


if __name__ == "__main__":
    main()
