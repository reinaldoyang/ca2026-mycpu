// SPDX-License-Identifier: MIT
// quiz-enc: write the instruction builders of Problem A of the quiz here, in RV32I
// assembly. The contracts are in quiz-enc.h; the checks in main.c say what each
// routine must return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); the arguments are in a0, a1, ... and the word comes back in a0; s0 to
// s11 and sp must come back as they were; a routine may call another one of this file.
// Every routine below returns zero, so every check fails until you replace it.

    .text

    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:                      # a0 = opcode, a1 = funct3, a2 = rd, a3 = rs1, a4 = imm (12 bits)
    slli    a4, a4, 20      # move each part to its place first
    slli    a3, a3, 15
    slli    a1, a1, 12
    slli    a2, a2, 7
    or      a4, a4, a3      # then join them in pairs
    or      a0, a0, a1
    or      a4, a4, a2
    or      a0, a0, a4
    ret

    .size quiz_mk_i, .-quiz_mk_i

    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = imm (-2048 to 2047)
    andi    t0, a3, -32     # upper part of imm (without the low 5 bits)
    andi    a3, a3, 31      # low 5 bits of imm
    or      t0, t0, a2      # add rs2
    slli    t0, t0, 5
    or      t0, t0, a1      # add rs1
    slli    t0, t0, 3
    or      t0, t0, a0      # add funct3
    slli    t0, t0, 5
    or      t0, t0, a3      # add the low 5 bits of imm
    slli    t0, t0, 7
    ori     a0, t0, 0x23    # add the store opcode
    ret
    .size quiz_mk_s, .-quiz_mk_s

    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = off (even, -4096 to 4094)
    andi    t1, a3, 0x7e0   # offset bits 10 to 5
    andi    t2, a3, 0x1e    # offset bits 4 to 1
    srli    t3, a3, 4       # offset bit 11 goes to bit 7
    or      t1, t1, a2      # rs2 needs the same shift, so join it now
    slli    t2, t2, 7
    andi    t3, t3, 0x80    # keep only that bit
    slli    t1, t1, 20
    srli    t4, a3, 12      # offset bit 12
    slli    a1, a1, 15      # rs1
    slli    a0, a0, 12      # funct3
    slli    t4, t4, 31      # offset bit 12 goes to the top
    or      t2, t2, t3      # join everything
    or      a0, a0, a1
    or      t1, t1, t4
    ori     t2, t2, 0x63    # the opcode
    or      a0, a0, t1
    or      a0, a0, t2
    ret
    .size quiz_mk_b, .-quiz_mk_b

    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:                      # a0 = rd, a1 = off (even, -1048576 to 1048574)
    lui     t0, 0x800ff     # mask for the offset bits already in place
    srli    t1, a1, 11
    andi    t2, a1, 0x7fe   # offset bits 10 to 1
    and     t0, t0, a1
    andi    t1, t1, 1       # offset bit 11
    slli    a0, a0, 7       # rd
    ori     t0, t0, 0x6f    # the opcode
    or      t2, t2, t1
    or      a0, a0, t0
    slli    t2, t2, 20
    or      a0, a0, t2
    ret
    .size quiz_mk_j, .-quiz_mk_j

    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:                      # a0 = opcode (lui 0x37, auipc 0x17), a1 = rd, a2 = imm20
    slli    a2, a2, 12      # move each part to its place first
    slli    a1, a1, 7
    or      a0, a0, a2      # then join them
    or      a0, a0, a1
    ret
    .size quiz_mk_u, .-quiz_mk_u
