# ==============================================================================
# Espelho Visual para MARS 4.5 — fpga/sort_fpga_soc.s
# Emula os dois modos do SoC na DE10-Lite:
#   1) Modo Padrao (SW[3]=0): vetor [9, 5, 8, 2, 7, 1]
#   2) Modo Aleatorio (SW[3]=1): 6 digitos aleatorios de 0 a 9 (syscall 42)
# Nota: Manter "Delayed branching" DESMARCADO em Settings no MARS 4.5.
# ==============================================================================

.data
mmio_padrao: .word 9, 5, 8, 2, 7, 1
v:           .word 0, 0, 0, 0, 0, 0
n:           .word 6

msg_r1:      .asciiz "=== [Modo Padrao SW[3]=0] ===\n"
msg_r2:      .asciiz "\n=== [Modo Aleatorio SW[3]=1 (0..9)] ===\n"
msg_antes:   .asciiz "Vetor antes:  "
msg_depois:  .asciiz "\nVetor depois: "
espaco:      .asciiz " "
quebra:      .asciiz "\n"

.text
.globl main

main:
    # --------------------------------------------------------------------------
    # RODADA 1: Modo Padrao (copia mmio_padrao[0..5] -> v[0..5])
    # --------------------------------------------------------------------------
    li   $v0, 4
    la   $a0, msg_r1
    syscall

    la   $t0, mmio_padrao
    la   $t1, v
    lw   $t2, n
    add  $t3, $zero, $zero      # i = 0

copia_padrao:
    slt  $t4, $t3, $t2
    beq  $t4, $zero, fim_copia_padrao
    sll  $t5, $t3, 2
    add  $t6, $t0, $t5
    lw   $t7, 0($t6)            # le mmio_padrao[i]
    add  $t6, $t1, $t5
    sw   $t7, 0($t6)            # grava em v[i]
    addi $t3, $t3, 1
    j    copia_padrao

fim_copia_padrao:
    li   $v0, 4
    la   $a0, msg_antes
    syscall

    la   $a0, v
    lw   $a1, n
    jal  print_vetor

    la   $a0, v
    lw   $a1, n
    jal  sort

    li   $v0, 4
    la   $a0, msg_depois
    syscall

    la   $a0, v
    lw   $a1, n
    jal  print_vetor

    li   $v0, 4
    la   $a0, quebra
    syscall

    # --------------------------------------------------------------------------
    # RODADA 2: Modo Aleatorio (gera 6 digitos 0..9 via syscall 42 -> v[0..5])
    # --------------------------------------------------------------------------
    li   $v0, 4
    la   $a0, msg_r2
    syscall

    la   $s0, v
    lw   $s1, n
    add  $s2, $zero, $zero      # i = 0

gera_aleatorio:
    slt  $t0, $s2, $s1
    beq  $t0, $zero, fim_gera_aleatorio

    li   $a0, 0                 # ID do gerador PRNG no MARS
    li   $a1, 10                # limite superior exclusivo -> [0, 9]
    li   $v0, 42                # random int range -> resultado em $a0
    syscall

    sll  $t1, $s2, 2
    add  $t2, $s0, $t1
    sw   $a0, 0($t2)            # grava digito aleatorio em v[i]

    addi $s2, $s2, 1
    j    gera_aleatorio

fim_gera_aleatorio:
    li   $v0, 4
    la   $a0, msg_antes
    syscall

    la   $a0, v
    lw   $a1, n
    jal  print_vetor

    la   $a0, v
    lw   $a1, n
    jal  sort

    li   $v0, 4
    la   $a0, msg_depois
    syscall

    la   $a0, v
    lw   $a1, n
    jal  print_vetor

    li   $v0, 4
    la   $a0, quebra
    syscall

    # Encerra o programa no MARS
    li   $v0, 10
    syscall

# ==============================================================================
# Procedimento auxiliar de impressao (exclusivo MARS)
# ==============================================================================
print_vetor:
    addi $sp, $sp, -16
    sw   $ra, 12($sp)
    sw   $s0, 8($sp)
    sw   $s1, 4($sp)
    sw   $s2, 0($sp)

    add  $s0, $a0, $zero        # $s0 = base do vetor
    add  $s1, $a1, $zero        # $s1 = tamanho n
    add  $s2, $zero, $zero      # indice i = 0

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
# Procedimento oficial sort + swap (identico a fpga/sort_fpga_soc.s)
# ==============================================================================
.set noreorder
.global sort

sort:
    addi $sp, $sp, -20
    sw   $ra, 16($sp)
    sw   $s3, 12($sp)
    sw   $s2, 8($sp)
    sw   $s1, 4($sp)
    sw   $s0, 0($sp)
    add  $s2, $a0, $zero        # $s2 = v
    add  $s3, $a1, $zero        # $s3 = n
    add  $s0, $zero, $zero      # i = 0

for1tst:
    slt  $t0, $s0, $s3          # i < n ?
    beq  $t0, $zero, exit1
    addi $s1, $s0, -1           # j = i - 1

for2tst:
    slti $t0, $s1, 0            # j < 0 ?
    bne  $t0, $zero, exit2
    sll  $t1, $s1, 2            # $t1 = j * 4
    add  $t2, $s2, $t1          # $t2 = &v[j]
    lw   $t3, 0($t2)            # $t3 = v[j]
    lw   $t4, 4($t2)            # $t4 = v[j+1]
    slt  $t0, $t4, $t3          # v[j+1] < v[j] ?
    beq  $t0, $zero, exit2
    add  $a0, $s2, $zero
    add  $a1, $s1, $zero
    jal  swap
    addi $s1, $s1, -1           # j -= 1
    j    for2tst

exit2:
    addi $s0, $s0, 1            # i += 1
    j    for1tst

exit1:
    lw   $s0, 0($sp)
    lw   $s1, 4($sp)
    lw   $s2, 8($sp)
    lw   $s3, 12($sp)
    lw   $ra, 16($sp)
    addi $sp, $sp, 20
    jr   $ra

swap:
    sll  $t0, $a1, 2            # $t0 = k * 4
    add  $t0, $a0, $t0          # $t0 = &v[k]
    lw   $t1, 0($t0)            # temp = v[k]
    lw   $t2, 4($t0)            # $t2 = v[k+1]
    sw   $t2, 0($t0)            # v[k] = v[k+1]
    sw   $t1, 4($t0)            # v[k+1] = temp
    jr   $ra
