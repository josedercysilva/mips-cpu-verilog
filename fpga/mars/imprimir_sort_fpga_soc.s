# ==============================================================================
# Espelho Fiel para MARS 4.5 — fpga/sort_fpga_soc.s
# Altera apenas a base de memoria ($a2 = ram_sim) e substitui halt por syscall
# de impressao no console Run I/O do MARS (padrao de imprimindo_isa.s).
# Nota: Manter "Delayed branching" DESMARCADO em Settings no MARS 4.5.
# ==============================================================================

.data
ram_sim:    .space 1024         # Simula ram[0..255] + MMIO (992..1012 = 0x3E0..0x3F4)
msg_titulo: .asciiz "=== Espelho MARS: sort_fpga_soc.s ===\n"
msg_antes:  .asciiz "Vetor antes:  "
msg_depois: .asciiz "\nVetor depois: "
espaco:     .asciiz " "
quebra:     .asciiz "\n"

.text
.globl main

main:
    la   $a2, ram_sim           # Base segura no segmento .data do MARS

    # Pre-carrega registradores MMIO simulados (992..1012) com [9, 5, 8, 2, 7, 1]
    addi $t0, $zero, 9
    sw   $t0, 992($a2)
    addi $t0, $zero, 5
    sw   $t0, 996($a2)
    addi $t0, $zero, 8
    sw   $t0, 1000($a2)
    addi $t0, $zero, 2
    sw   $t0, 1004($a2)
    addi $t0, $zero, 7
    sw   $t0, 1008($a2)
    addi $t0, $zero, 1
    sw   $t0, 1012($a2)

    # Mesmo prologo de fpga/sort_fpga_soc.s (usando base $a2)
    lw   $t0, 992($a2)          # le v[0] via MMIO
    sw   $t0, 0($a2)            # grava em ram[0]
    lw   $t0, 996($a2)          # le v[1] via MMIO
    sw   $t0, 4($a2)            # grava em ram[1]
    lw   $t0, 1000($a2)         # le v[2] via MMIO
    sw   $t0, 8($a2)            # grava em ram[2]
    lw   $t0, 1004($a2)         # le v[3] via MMIO
    sw   $t0, 12($a2)           # grava em ram[3]
    lw   $t0, 1008($a2)         # le v[4] via MMIO
    sw   $t0, 16($a2)           # grava em ram[4]
    lw   $t0, 1012($a2)         # le v[5] via MMIO
    sw   $t0, 20($a2)           # grava em ram[5]

    # Imprime vetor antes de ordenar
    li   $v0, 4
    la   $a0, msg_titulo
    syscall
    li   $v0, 4
    la   $a0, msg_antes
    syscall
    add  $a0, $a2, $zero
    addi $a1, $zero, 6
    jal  print_vetor

    # Chamada oficial sort(ram_sim, 6)
    add  $a0, $a2, $zero        # $a0 = base do vetor (ram_sim)
    addi $a1, $zero, 6          # $a1 = n (6 elementos)
    jal  sort                   # chama sort(v, 6)

    # No lugar de halt: j halt, imprime o vetor ordenado e encerra no MARS
    j    imprimir

imprimir:
    li   $v0, 4
    la   $a0, msg_depois
    syscall
    add  $a0, $a2, $zero
    addi $a1, $zero, 6
    jal  print_vetor
    li   $v0, 4
    la   $a0, quebra
    syscall
    li   $v0, 10
    syscall

print_vetor:
    addi $sp, $sp, -16
    sw   $ra, 12($sp)
    sw   $s0, 8($sp)
    sw   $s1, 4($sp)
    sw   $s2, 0($sp)
    add  $s0, $a0, $zero
    add  $s1, $a1, $zero
    add  $s2, $zero, $zero

print_loop:
    slt  $t0, $s2, $s1
    beq  $t0, $zero, print_fim
    sll  $t1, $s2, 2
    add  $t2, $s0, $t1
    lw   $a0, 0($t2)
    li   $v0, 1
    syscall
    li   $v0, 4
    la   $a0, espaco
    syscall
    addi $s2, $s2, 1
    j    print_loop

print_fim:
    lw   $s2, 0($sp)
    lw   $s1, 4($sp)
    lw   $s0, 8($sp)
    lw   $ra, 12($sp)
    addi $sp, $sp, 16
    jr   $ra

# ==============================================================================
# Procedimento oficial sort + swap (100% identico a fpga/sort_fpga_soc.s)
# ==============================================================================
.set noreorder
.global sort

sort:
    addi $sp, $sp, -20
    sw $ra, 16($sp)
    sw $s3, 12($sp)
    sw $s2, 8($sp)
    sw $s1, 4($sp)
    sw $s0, 0($sp)
    add $s2, $a0, $zero     # $s2 = v
    add $s3, $a1, $zero     # $s3 = n
    add $s0, $zero, $zero   # i = 0

for1tst:
    slt $t0, $s0, $s3       # i < n ?
    beq $t0, $zero, exit1
    addi $s1, $s0, -1       # j = i - 1

for2tst:
    slti $t0, $s1, 0        # j < 0 ?
    bne $t0, $zero, exit2
    sll $t1, $s1, 2         # $t1 = j * 4
    add $t2, $s2, $t1       # $t2 = &v[j]
    lw $t3, 0($t2)          # $t3 = v[j]
    lw $t4, 4($t2)          # $t4 = v[j+1]
    slt $t0, $t4, $t3       # v[j+1] < v[j] ?
    beq $t0, $zero, exit2
    add $a0, $s2, $zero
    add $a1, $s1, $zero
    jal swap
    addi $s1, $s1, -1       # j -= 1
    j for2tst

exit2:
    addi $s0, $s0, 1        # i += 1
    j for1tst

exit1:
    lw $s0, 0($sp)
    lw $s1, 4($sp)
    lw $s2, 8($sp)
    lw $s3, 12($sp)
    lw $ra, 16($sp)
    addi $sp, $sp, 20
    jr $ra

swap:
    sll $t0, $a1, 2         # $t0 = k * 4
    add $t0, $a0, $t0       # $t0 = &v[k]
    lw $t1, 0($t0)          # temp = v[k]
    lw $t2, 4($t0)          # $t2 = v[k+1]
    sw $t2, 0($t0)          # v[k] = v[k+1]
    sw $t1, 4($t0)          # v[k+1] = temp
    jr $ra
