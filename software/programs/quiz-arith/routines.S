// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b modulo 2^32, a = a0, b = a1
    bgeu    a0, a1, 1f      # put the smaller number in a1: fewer steps
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0
1:
    mv      a2, a0
    li      a0, 0           # the result so far
    beqz    a1, 4f
2:
    andi    t0, a1, 1       # is the last bit of a1 a 1?
    beqz    t0, 3f
    add     a0, a0, a2      # yes: add
3:
    slli    a2, a2, 1       # double
    srli    a1, a1, 1       # next bit
    bnez    a1, 2b
4:
    ret
    .size quiz_mulu, .-quiz_mulu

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

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a * b in Q15, rounded, a tie away from zero
    xor     a5, a0, a1      # negative if the signs are different
    lui     a2, 4           # start with 16384 (one half), for rounding
    bgez    a0, 1f
    neg     a0, a0          # make a positive
1:
    bgez    a1, 2f
    neg     a1, a1          # make b positive
2:
    bgeu    a0, a1, 3f      # smaller number in a1
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0
3:
    two_bits a2, a0, a1, 1  # bits 0 to 3
    two_bits a2, a0, a1, 4
    srli    a4, a1, 8       # the high bits of b
    andi    t2, a1, -16     # anything left above bit 3?
    beqz    t2, 4f
    two_bits a2, a0, a1, 16 # bits 4 to 7
    two_bits a2, a0, a1, 64
    beqz    a4, 4f          # anything left above bit 7?
    two_bits a2, a0, a4, 1  # bits 8 to 13
    two_bits a2, a0, a4, 4
    two_bits a2, a0, a4, 16
    andi    t0, a4, 64      # bit 14
    andi    t1, a4, 128     # bit 15: only for -32768 * -32768
    beqz    t0, 5f
    add     a2, a2, a0
5:
    bnez    t1, 7f
4:
    srli    a0, a2, 15      # divide by 2^15
    bgez    a5, 6f
    neg     a0, a0          # put the sign back
6:
    ret
7:
    slli    a0, a0, 1
    add     a2, a2, a0
    j       4b
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    mv      a2, a0          # the remainder
    li      a0, 0           # the answer
    li      a3, 1           # the answer bit we are working on
    bgeu    a1, a2, 2f
1:                          # move d left until it is as big as n
    bltz    a1, 2f
    slli    a1, a1, 1
    slli    a3, a3, 1
    bltu    a1, a2, 1b
2:
    bltu    a2, a1, 3f      # does d fit?
    sub     a2, a2, a1      # yes: subtract it
    or      a0, a0, a3      # and write a 1
3:
    srli    a1, a1, 1       # move d back to the right
    srli    a3, a3, 1
    bnez    a3, 2b
    mv      a1, a2          # return the remainder
    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    mv      a1, a0          # what is left of x
    li      a0, 0           # the root so far
    lui     a3, 0x10000     # a power of 4
    bgeu    a1, a3, 2f
1:                          # skip the powers of 4 that are too big
    srli    a3, a3, 4       # two powers at a time
    bltu    a1, a3, 1b
2:
    slli    a2, a3, 2
    # the assembler writes this block 8 times, so there is no jump back
    .rept   8
    add     t0, a0, a2      # what we would have to subtract
    srli    a0, a0, 1
    srli    a3, a2, 2       # prepare the next power early
    bltu    a1, t0, 3f      # does it fit?
    add     a0, a0, a2      # yes: add this bit to the root
    sub     a1, a1, t0      # and subtract
3:
    add     t0, a0, a3      # the same again, with the power in a3
    srli    a0, a0, 1
    srli    a2, a3, 2
    bltu    a1, t0, 4f
    add     a0, a0, a3
    sub     a1, a1, t0
4:
    beqz    a2, 5f          # no powers left: finished
    .endr
5:
    ret

    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = the smaller of a0 and a1 (signed)
    bge     a1, a0, 1f      # b >= a: a is already the answer
    mv      a0, a1          # otherwise take b
1:
    ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = the leading zeros of a0 (a0 != 0)
    li      a1, 1           # the count (the last step corrects the 1)
    srli    t0, a0, 16      # are the top 16 bits all 0?
    bnez    t0, 1f
    addi    a1, a1, 16      # yes: count 16 and move them out
    slli    a0, a0, 16
1:
    srli    t0, a0, 24      # the same with 8 bits
    bnez    t0, 2f
    addi    a1, a1, 8
    slli    a0, a0, 8
2:
    srli    t0, a0, 28      # with 4 bits
    bnez    t0, 3f
    addi    a1, a1, 4
    slli    a0, a0, 4
3:
    srli    t0, a0, 30      # with 2 bits
    bnez    t0, 4f
    addi    a1, a1, 2
    slli    a0, a0, 2
4:
    srli    a0, a0, 31      # 1 if the top bit is a 1 now
    sub     a0, a1, a0
    ret
    .size quiz_clz5, .-quiz_clz5
