// SPDX-License-Identifier: MIT
// T5 Q3: the same loop twice, one store in every iteration. The first loop
// stores to a VGA palette entry (a device), the second one to the RAM. The
// counters around them are those of perf.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"

#define CSRR(csr)                                                         \
    ({                                                                    \
        uint32_t v_;                                                      \
        __asm__ volatile(ZICSR_ON "csrr %0, " #csr ZICSR_OFF : "=r"(v_)); \
        v_;                                                               \
    })
#define CSRW(csr, v) \
    __asm__ volatile(ZICSR_ON "csrw " #csr ", %0" ZICSR_OFF : : "r"(v))

#define INHIBIT_ALL 0x7fdu  // CY, IR, HPM3..HPM10

#define LOOPS 1000

static uint32_t ram_word;

static __attribute__((noinline)) void store_loop(uint32_t address)
{
    uint32_t n = LOOPS;

    __asm__ volatile(
        "1:  sw      %0, 0(%1)\n"
        "    addi    %0, %0, -1\n"
        "    bnez    %0, 1b"
        : "+r"(n)
        : "r"(address)
        : "memory");
}

static void device_loop(void)
{
    store_loop(VGA_BASE + VGA_PALETTE);
}

static void ram_loop(void)
{
    store_loop((uint32_t) (uintptr_t) &ram_word);
}

// Freeze and zero the counters, let them run around work(), and print them.
static int measure(const char *name, void (*work)(void))
{
    uint32_t c[10];

    CSRW(mcountinhibit, INHIBIT_ALL);
    CSRW(mhpmevent3, HPM_EVENT_DIVIDER_BUSY);
    CSRW(mhpmevent4, HPM_EVENT_TAKEN_BRANCH);
    CSRW(mhpmevent5, HPM_EVENT_TRAP_TAKEN);
    CSRW(mhpmevent6, HPM_EVENT_LOAD_USE_STALL);
    CSRW(mhpmevent7, HPM_EVENT_FLUSH_BUBBLE);
    CSRW(mhpmevent8, HPM_EVENT_INSTRUCTION_WAIT);
    CSRW(mhpmevent9, HPM_EVENT_DATA_WAIT);
    CSRW(mhpmevent10, HPM_EVENT_OTHER);
    CSRW(mcycle, 0);
    CSRW(minstret, 0);
    CSRW(mhpmcounter3, 0);
    CSRW(mhpmcounter4, 0);
    CSRW(mhpmcounter5, 0);
    CSRW(mhpmcounter6, 0);
    CSRW(mhpmcounter7, 0);
    CSRW(mhpmcounter8, 0);
    CSRW(mhpmcounter9, 0);
    CSRW(mhpmcounter10, 0);
    CSRW(mcountinhibit, 0);

    work();

    CSRW(mcountinhibit, INHIBIT_ALL);
    c[0] = CSRR(mcycle);
    c[1] = CSRR(minstret);
    c[2] = CSRR(mhpmcounter3);
    c[3] = CSRR(mhpmcounter4);
    c[4] = CSRR(mhpmcounter5);
    c[5] = CSRR(mhpmcounter6);
    c[6] = CSRR(mhpmcounter7);
    c[7] = CSRR(mhpmcounter8);
    c[8] = CSRR(mhpmcounter9);
    c[9] = CSRR(mhpmcounter10);
    CSRW(mcountinhibit, 0);

    printf("perf: %s: mcycle %u, minstret %u\n", name, (unsigned) c[0],
           (unsigned) c[1]);
    for (int e = 1; e <= 8; e++)
        printf("perf: %s: event %d: %u\n", name, e, (unsigned) c[e + 1]);

    // the lost cycles must be the sum of events 1, 4, 5, 6, 7 and 8
    int exact = c[0] - c[1] == c[2] + c[5] + c[6] + c[7] + c[8] + c[9];
    printf("%s: partition %s\n", name, exact ? "exact" : "wrong");
    return exact;
}

int main(void)
{
    int device_ok = measure("device", device_loop);
    int ram_ok = measure("ram", ram_loop);

    return device_ok && ram_ok ? 0 : 1;
}
