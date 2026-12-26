// SPDX-License-Identifier: MIT
// T4 Q2: my sequence (an ALU result, two nops, a branch that reads it) in a
// loop. The branch is not taken, because a1 is 14. The two nops before the
// branch of the loop itself keep that one from adding stalls of its own.

#include <stdio.h>

int main(void)
{
    __asm__ volatile(
        "    li      t1, 7\n"
        "    li      t0, 100\n"
        "1:  add     a1, t1, t1\n"  // the sequence starts here
        "    nop\n"
        "    nop\n"
        "    beq     a1, zero, 2f\n"  // reads a1: does it have to wait?
        "2:  addi    t0, t0, -1\n"    // the loop around it
        "    nop\n"
        "    nop\n"
        "    bnez    t0, 1b"
        :
        :
        : "t0", "t1", "a1");
    printf("hazloop: done\n");
    return 0;
}
