// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine
// must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// quiz_states (the array of states) is defined by main.c: use
// lui/addi with %hi(quiz_states) and %lo(quiz_states). The tables of the network
// come in through the pointer in a1 of quiz_net.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o, p = a0, o = a1
    slli    t0, a0, 6
    sub     t0, t0, a0      # t0 = 63 * p
    slli    a0, t0, 4       # 16 * t0
    add     a0, a0, t0      # 17 * t0
    slli    t0, t0, 1
    add     a0, a0, t0      # 19 * t0 = 1197 * p
    add     a0, a0, a1      # + o
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i, i = a0
    lui     t0, %hi(quiz_states)
    slli    t1, a0, 7       # 128 * i
    slli    a0, a0, 1       # 2 * i
    addi    t0, t0, %lo(quiz_states)
    add     a0, a0, t1      # 130 * i
    add     a0, a0, t0      # + the start of the array
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # element dst = element src, dst = a0, src = a1 (even)
    lui     t2, %hi(quiz_states)
    slli    t1, a1, 7       # 128 * src
    slli    a1, a1, 1       # 2 * src
    addi    t2, t2, %lo(quiz_states)
    slli    t0, a0, 7       # 128 * dst
    add     a1, a1, t1      # 130 * src
    slli    a0, a0, 1       # 2 * dst
    add     t0, t0, t2
    add     a1, a1, t2      # address of src
    add     a0, a0, t0      # address of dst
    lhu     a6, 128(a1)     # read the last 2 bytes early
    # the assembler repeats this block 8 times: 8 * 16 = 128 bytes
    .irp    at, 0, 16, 32, 48, 64, 80, 96, 112
    lw      a2, \at+0(a1)   # read 4 words
    lw      a3, \at+4(a1)
    lw      a4, \at+8(a1)
    lw      a5, \at+12(a1)
    sw      a2, \at+0(a0)   # write 4 words
    sw      a3, \at+4(a0)
    sw      a4, \at+8(a0)
    sw      a5, \at+12(a0)
    .endr
    sh      a6, 128(a0)     # write the last 2 bytes
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b, a = a0, b = a1 from -4096 to 4096
    bgez    a1, 1f
    neg     a1, a1          # b is negative: flip both signs,
    neg     a0, a0          # the product stays the same
1:                          # bits 0 to 3, as in quiz_mulq15
    andi    t0, a1, 1
    andi    t1, a1, 2
    slli    a3, a0, 1
    neg     t0, t0          # 1 becomes all ones, 0 stays 0
    andi    t2, a1, 4
    slli    a4, a0, 2
    and     a2, a0, t0      # the result starts as a or 0
    andi    t3, a1, 8
    beqz    t1, 2f
    add     a2, a2, a3
2:
    slli    a3, a0, 3
    beqz    t2, 3f
    add     a2, a2, a4
3:
    srli    a1, a1, 4       # get the next 4 bits ready
    beqz    t3, 4f
    add     a2, a2, a3
4:
    beqz    a1, 9f          # no bits left: finished
    slli    a0, a0, 4

    andi    t0, a1, 1       # bits 4 to 7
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
    slli    a0, a0, 2       # a0 = 256 * a now

    andi    t2, a1, 16      # is b exactly 4096?
    andi    t0, a1, 1       # bits 8 to 11: the last block
    andi    t1, a1, 2
    slli    a3, a0, 1
    bnez    t2, 10f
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
    mv      a0, a2
    ret
10:
    slli    a0, a0, 4       # b = 4096: 256 * a * 16
    ret
    .size quiz_mul16, .-quiz_mul16

        # Two bits of a multiplication: sum = sum + a * (two bits of b).
    # Afterwards a is 4 times bigger, ready for the next two bits.
    .macro two_bits sum, a, b, bit
    andi    t0, \b, \bit        # test the first bit
    andi    t1, \b, 2*\bit      # test the second bit
    slli    t4, \a, 1           # 2 * a
    beqz    t0, 77f
    add     \sum, \sum, \a      # first bit is 1: add a
77:
    slli    \a, \a, 2           # 4 * a
    beqz    t1, 78f
    add     \sum, \sum, t4      # second bit is 1: add 2 * a
78:
    .endm

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = the sine of u in Q4.12, u = a0, tables at a1
    srli    a4, a0, 12      # 1 only when u = 4096
    lui     t5, 4           # 16384
    lui     t6, 8
    srl     a0, a0, a4      # then use u = 2048, and 2 * W below
    lh      a2, 48(a1)      # B2
    addi    t6, t6, -1      # 32767
    srli    a5, a0, 10      # the high bits of u
    addi    a7, a1, 50      # where TAB starts
    addi    a6, a1, 16      # where W ends: the loop stops here
    slli    a2, a2, 12      # sum = B2 * 4096
1:                          # one round for each of the 8 units
    # step 1: t = ((W * u) >> 12) + B + 16384 (u has 12 bits)
    lh      t3, 0(a1)       # W
    lh      t2, 16(a1)      # B
    sll     t3, t3, a4      # 2 * W when u was 4096
    add     t2, t2, t5
    slli    t2, t2, 12
    .irp    bit, 1, 4, 16, 64, 256
    two_bits t2, t3, a0, \bit
    .endr
    two_bits t2, t3, a5, 1
    srai    t2, t2, 12

    # step 2: keep t between 0 and 32767
    bgez    t2, 4f
    li      t2, 0
4:
    bge     t6, t2, 5f
    mv      t2, t6
5:
    # step 3: look t up in TAB, and go part of the way to the next entry
    srli    t3, t2, 10      # i = the position in the table
    andi    a3, t2, 1023    # f = how far we are past entry i (10 bits)
    slli    t3, t3, 1
    add     t3, t3, a7
    lh      t2, 0(t3)       # TAB[i]
    lh      t4, 2(t3)       # TAB[i + 1]
    sub     t3, t4, t2      # the difference
    slli    t2, t2, 10
    .irp    bit, 1, 4, 16, 64, 256
    two_bits t2, t3, a3, \bit
    .endr
    srai    a3, t2, 10      # the value from the table

    # step 4: sum = sum + V * value (value has 12 bits, or is 4096)
    lh      t3, 32(a1)      # V
    bgez    a3, 6f
    neg     a3, a3          # value is negative: flip both signs
    neg     t3, t3
6:
    .irp    bit, 1, 4, 16, 64, 256
    two_bits a2, t3, a3, \bit
    .endr
    srli    a3, a3, 10      # the high bits of the value
    slli    t4, t3, 1
    addi    a1, a1, 2       # next unit
    andi    t0, a3, 1
    andi    t1, a3, 2
    andi    t2, a3, 4       # is the value exactly 4096?
    beqz    t0, 2f
    add     a2, a2, t3
2:
    beqz    t1, 3f
    add     a2, a2, t4
3:
    bnez    t2, 8f
7:
    bne     a1, a6, 1b
    srai    a0, a2, 12      # sum / 4096
    ret
8:                          # value = 4096: add 4096 * V
    slli    t3, t3, 2
    add     a2, a2, t3
    j       7b
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum over m = n..0 of (x ^ m), n = a0, x = a1
    beqz    a0, 1f          # n = 0: the answer is x
    addi    sp, sp, -16     # make room on the stack
    sw      ra, 12(sp)      # save the return address
    xor     t0, a0, a1
    sw      t0, 8(sp)       # save x ^ n
    addi    a0, a0, -1
    jal     ra, quiz_dfs    # a0 = quiz_dfs(n - 1, x)
    lw      t0, 8(sp)       # get x ^ n back
    lw      ra, 12(sp)
    addi    sp, sp, 16
    add     a0, a0, t0      # add it to the answer
    ret
1:
    mv      a0, a1
    ret
    .size quiz_dfs, .-quiz_dfs
