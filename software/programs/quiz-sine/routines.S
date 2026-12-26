// SPDX-License-Identifier: MIT
// quiz-sine: write the routines of Problem D of the quiz here, in RV32I
// assembly. The contracts are in quiz-sine.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// The harness gives no table: the coefficients A, B and C of quiz_sinq are yours
// to derive and to place (quiz-sine.h says how), and so is Q = 1024.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = the BF16 pattern of the binary32 pattern a0 (no NaN)
    srli    t0, a0, 16
    lui     t1, 8           # 0x8000
    addi    a0, a0, -1      # -1 and + 0x8000 together add 0x7FFF
    andi    t0, t0, 1       # the lowest bit of the part we keep
    add     a0, a0, t1
    add     a0, a0, t0      # add that bit: a tie goes to even
    srli    a0, a0, 16      # keep only the top 16 bits
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0 to Q), a1 = 1 when the sine of the angle a0 is negative
    srli    a1, a0, 11
    li      t0, 1024        # a quarter turn
    andi    a0, a0, 0x7ff   # position inside the half turn
    andi    a1, a1, 1       # bit 11: 1 means the sine is negative
    bgeu    t0, a0, 1f      # 1024 or less: already done
    slli    t0, t0, 1       # 2048, a half turn
    sub     a0, t0, a0      # otherwise mirror it
1:
    ret
    .size quiz_fold, .-quiz_fold

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = (a0 * a1) >> 15, unsigned, the product below 2^32
    bgeu    a0, a1, 1f      # put the smaller number in a1: fewer steps
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0
1:                          # bits 0 to 3
    andi    t0, a1, 1       # test bit 0
    andi    t1, a1, 2       # test bit 1
    slli    a3, a0, 1       # 2 * a
    neg     t0, t0          # 1 becomes all ones, 0 stays 0
    andi    t2, a1, 4       # test bit 2
    slli    a4, a0, 2       # 4 * a
    and     a2, a0, t0      # the result starts as a or 0
    andi    t3, a1, 8       # test bit 3
    beqz    t1, 2f
    add     a2, a2, a3      # bit 1 is 1: add 2 * a
2:
    slli    a3, a0, 3       # 8 * a
    beqz    t2, 3f
    add     a2, a2, a4      # bit 2 is 1: add 4 * a
3:
    srli    a1, a1, 4       # get the next 4 bits ready
    beqz    t3, 4f
    add     a2, a2, a3      # bit 3 is 1: add 8 * a
4:
    beqz    a1, 9f          # no bits left: finished
    slli    a0, a0, 4       # 16 * a, for the next block

    .rept   2               # bits 4 to 7, then bits 8 to 11
    andi    t0, a1, 1
    andi    t1, a1, 2
    slli    a3, a0, 1
    beqz    t0, 5f
    add     a2, a2, a0
5:
    andi    t0, a1, 4
    slli    a0, a0, 2
    beqz    t1, 6f
    add     a2, a2, a3
6:
    andi    t1, a1, 8
    slli    a3, a0, 1
    beqz    t0, 7f
    add     a2, a2, a0
7:
    srli    a1, a1, 4
    beqz    t1, 8f
    add     a2, a2, a3
8:
    beqz    a1, 9f
    slli    a0, a0, 2
    .endr

    andi    t0, a1, 1       # bits 12 to 15: the last block
    andi    t1, a1, 2
    slli    a3, a0, 1
    beqz    t0, 5f
    add     a2, a2, a0
5:
    andi    t0, a1, 4
    slli    a0, a0, 2
    beqz    t1, 6f
    add     a2, a2, a3
6:
    andi    t1, a1, 8
    slli    a3, a0, 1
    beqz    t0, 7f
    add     a2, a2, a0
7:
    beqz    t1, 9f
    add     a2, a2, a3
9:
    srli    a0, a2, 15      # divide by 2^15
    ret
    .size quiz_mulq15, .-quiz_mulq15

    # Two bits of a multiplication: sum = sum + a * (two bits of b).
    # Afterwards a is 4 times bigger, ready for the next two bits.
    .macro two_bits sum, a, b, bit
    andi    t0, \b, \bit        # test the first bit
    andi    t1, \b, 2*\bit      # test the second bit
    slli    a3, \a, 1           # 2 * a
    beqz    t0, 77f
    add     \sum, \sum, \a      # first bit is 1: add a
77:
    slli    \a, \a, 2           # 4 * a
    beqz    t1, 78f
    add     \sum, \sum, a3      # second bit is 1: add 2 * a
78:
    .endm

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / Q) in Q15, x = a0 from 0 to Q
    andi    t0, a0, 1024
    li      a2, 0
    mv      a5, a0
    bnez    t0, 9f          # x = 1024 is the only one with 11 bits

    # a2 = x * x (x has 10 bits)
    .irp    bit, 1, 4, 16, 64, 256
    two_bits a2, a5, a0, \bit
    .endr
    srli    a1, a2, 5       # u2 = (x * x) >> 5

    # t = B - ((C * u2) >> 15), with C = 2269 = 9 * 252 + 1
    li      a5, 20922       # B
    slli    t0, a1, 3
    srli    a4, a1, 10      # the high bits of u2, for later
    li      a2, 0
    add     t0, t0, a1      # 9 * u2
    andi    t3, a4, 16      # bit 14 of u2, for later
    li      a6, 51421       # A, for later
    slli    t1, t0, 8       # 256 * (9 * u2)
    slli    t2, t0, 2       #   4 * (9 * u2)
    sub     t1, t1, t2      # 252 * (9 * u2)
    add     t1, t1, a1      # 2269 * u2
    srli    t1, t1, 15
    sub     a5, a5, t1

    # a2 = u2 * t (u2 has 15 bits: 10, then 4, then 1)
    .irp    bit, 1, 4, 16, 64, 256
    two_bits a2, a5, a1, \bit
    .endr
    .irp    bit, 1, 4
    two_bits a2, a5, a4, \bit
    .endr
    beqz    t3, 3f
    add     a2, a2, a5
3:
    srli    a2, a2, 15
    sub     a5, a6, a2      # t = A - ((u2 * t) >> 15)

    # a2 = x * t
    li      a2, 0
    .irp    bit, 1, 4, 16, 64, 256
    two_bits a2, a5, a0, \bit
    .endr
    srli    a0, a2, 10      # p = (x * t) >> 10
    ret
9:
    lui     a0, 8           # x = 1024: the sine of 90 degrees, 32768
    ret
    .size quiz_sinq, .-quiz_sinq
