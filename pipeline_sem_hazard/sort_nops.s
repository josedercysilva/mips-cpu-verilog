# Bubble Sort adaptado com insercao mecanica de NOPs (sem reordenacao)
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
