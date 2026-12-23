#ifndef KEST_MODE_H
#define KEST_MODE_H

#include <stdint.h>

// How a thread works numbers out: which way it rounds, whether it turns what is
// under the smallest normal number into nought, and whether a division by
// nought traps. It is a register of the processor and the host's, and a library
// that wants speed may have changed it without a word. The profile is worked
// out in one mode: to the nearest, nothing flushed, nothing trapped. So a call
// from the host that works anything out takes that mode on, where it is not the
// one there is, and gives the host's back.
//
// A compiler does not know that arithmetic hangs on this register, and may move
// it past the two below where its answer is not written to memory. So what
// takes the mode on and gives it back does nothing else: it calls a function
// marked `KEST_IN_ONE_MODE`, whose body stays where the call is.
#if defined(_MSC_VER) && !defined(__clang__)
#define KEST_IN_ONE_MODE __declspec(noinline)
#else
#define KEST_IN_ONE_MODE __attribute__((noinline))
#endif

// Takes the profile's mode on, and says what the host's was.
uint32_t kest_mode_enter(void);

// And gives the host's back, from the profile's.
void kest_mode_leave(uint32_t host);

// The same for what the C library rounds by where it reads a number and writes
// one. On x86 that is the older unit's own word, which `fesetround` sets beside
// the other register: glibc asks it for the way to round, and others work in
// that unit. On x86-64 a program works nothing out there, so it is taken on
// around those two and not at every call, and around a function of the host's
// that promised to be `deterministic`, which may do as it likes. On 32-bit x86
// a whole number of sixty-four bits becomes a real there, by the host's word.
uint32_t kest_mode_library_enter(void);
void kest_mode_library_leave(uint32_t host);

#endif
