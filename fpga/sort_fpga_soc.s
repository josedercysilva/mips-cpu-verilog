# Firmware bare-metal MMIO para DE10-Lite SoC (16 instrucoes, sem NOPs)
.set noreorder
.text
.global main

main:
    lw $t0, 992($zero)     # le v[0] do LFSR/padrao via MMIO
    sw $t0, 0($zero)      # grava em ram[0]
    lw $t0, 996($zero)     # le v[1] do LFSR/padrao via MMIO
    sw $t0, 4($zero)      # grava em ram[1]
    lw $t0, 1000($zero)     # le v[2] do LFSR/padrao via MMIO
    sw $t0, 8($zero)      # grava em ram[2]
    lw $t0, 1004($zero)     # le v[3] do LFSR/padrao via MMIO
    sw $t0, 12($zero)      # grava em ram[3]
    lw $t0, 1008($zero)     # le v[4] do LFSR/padrao via MMIO
    sw $t0, 16($zero)      # grava em ram[4]
    lw $t0, 1012($zero)     # le v[5] do LFSR/padrao via MMIO
    sw $t0, 20($zero)      # grava em ram[5]
    addi $a0, $zero, 0      # $a0 = base do vetor (0x00)
    addi $a1, $zero, 6      # $a1 = n (6 elementos)
    jal sort                # chama sort(v, 6)

halt:
    j halt                  # estaciona apos ordenar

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
