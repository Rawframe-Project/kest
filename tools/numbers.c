/* The library reads and writes a number as a C library does that makes no
   mistake, and asks none: every number below is held to `strtod` and `printf`,
   bit for bit and byte for byte, in the C locale this program starts in.
 *
 * First a table of what is easy to get wrong, then every power of two there is
 * with its neighbours, and then numbers out of a seeded generator: any bits,
 * short decimals, digits as they fall, decimals close to half way between two
 * `f32`, and whole numbers half way between two that a `double` can be, alone
 * and with a digit far behind them. Those last are held to what they are known
 * to be, because Microsoft's `strtod` drops what is past 768 digits and its
 * `strtof` takes `37799.111328125`, a half, to the odd one. The text
 * the language writes is held to what it promises: it is read back as the
 * number, and no text of fewer digits is.
 *
 * And what a division of two numbers leaves over is held to `fmod`.
 */

#include <errno.h>
#include <float.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "real.h"
#include "types.h"

#define ROUNDS 40000
#define LONGEST 2048

static const char *const READ[] = {
    "1.5",
    "1e-3",
    "-0.0",
    "+2.5e+10",
    "0.30000000000000004",
    ".5",
    "5.",
    "1.2.3",
    "7e",
    "7e+",
    "0x1.8p3",
    "0x.8",
    "0X1P-1074",
    "0x1P-1075",
    "0x1.00000000000001p-1075",
    "0x",
    "0x1.fffffffffffff8p1023",
    "0x1.fffffffffffff7ffffffffp1023",
    "0x123456789abcdef0123456789p-4",
    "inf",
    "-Infinity",
    "infinit",
    "1e400",
    "-1e-400",
    "0e999999999999999999999",
    "1e99999999999999999999999",
    "1e-99999999999999999999999",
    "4.9406564584124654e-324",
    "2.4703282292062327e-324",
    "2.4703282292062328e-324",
    "2.2250738585072011e-308",
    "1.7976931348623157e308",
    "1.7976931348623158e308",
    "1.7976931348623159e308",
    // The same about the ends of an `f32`, and one between two of them that the
    // nearest `f64` is half way between.
    "0x1p-150",
    "0x1.0000000000000001p-150",
    "7.0064923216240853e-46",
    "7.0064923216240862e-46",
    "3.4028234663852886e38",
    "3.4028235677973364e38",
    "3.4028235677973367e38",
    "0x1.ffffffp127",
    "1.0000001788139343",
    "  \t42.25rest",
    "9007199254740993",
    "",
    "-",
    ".",
    "e5",
    "in",
    ",5",
    ("\xd9\xab"
     "5"),
};

static unsigned long wrong;

static uint64_t bits_of(double value) {
    uint64_t bits = 0;
    memcpy(&bits, &value, sizeof(bits));
    return bits;
}

static double real_of(uint64_t bits) {
    double value = 0.0;
    memcpy(&value, &bits, sizeof(value));
    return value;
}

static void say(const char *what, const char *text, double ours,
                double theirs) {
    if (wrong++ < 20) {
        printf("%s `%.60s`: %a, and %a is right\n", what, text, ours, theirs);
    }
}

static void say_text(int digits, double value, const char *ours,
                     const char *theirs) {
    if (wrong++ < 20) {
        printf("%a written to %d digits: `%s`, and the C library writes `%s`\n",
               value, digits < 0 ? 6 : digits, ours, theirs);
    }
}

static void read_text(const char *text) {
    char *end = NULL;
    char *c_end = NULL;
    // Only a number written too large is said to be, and not an infinity.
    int digits = strpbrk(text, "nN") == NULL;
    for (int narrow = 0; narrow < 2; narrow++) {
        double theirs =
            narrow ? (double)strtof(text, &c_end) : strtod(text, &c_end);
        errno = 0;
        double ours = kest_real_read(text, &end, narrow != 0);
        int too_large = errno == ERANGE;
        const char *what = narrow ? "read as an `f32`" : "read";
        if (bits_of(ours) != bits_of(theirs) || end != c_end) {
            say(what, text, ours, theirs);
        }
        if (too_large != (digits && isinf(theirs))) {
            say("wrongly said to be too large or not", text, ours, theirs);
        }
        double within = kest_real_read_within(text, strlen(text), narrow != 0);
        if (digits && bits_of(within) != bits_of(theirs)) {
            say(what, text, within, theirs);
        }
    }
}

// A text whose number is known.
static void read_as(const char *text, double right, bool narrow) {
    double ours = kest_real_read(text, NULL, narrow);
    double within = kest_real_read_within(text, strlen(text), narrow);
    if (bits_of(ours) != bits_of(right) || bits_of(within) != bits_of(right)) {
        say(narrow ? "read as an `f32`" : "read", text, ours, right);
    }
}

// `%g` leaves no nought at the end of a fraction. Apple's `printf` leaves one
// where it rounded down from half way: `6.35850e+06` for 6358505 to six digits.
static void without_noughts(char *text) {
    if (strchr(text, '.') == NULL) {
        return;
    }
    char *stop = strchr(text, 'e');
    if (stop == NULL) {
        stop = text + strlen(text);
    }
    char *last = stop;
    while (last[-1] == '0') {
        last--;
    }
    if (last[-1] == '.') {
        last--;
    }
    memmove(last, stop, strlen(stop) + 1);
}

static void write_real(double value, bool narrow) {
    char ours[64];
    char theirs[64];
    int most = narrow ? 9 : 17;
    size_t length = 0;
    for (int digits = -1; digits <= 17; digits += digits < 0 ? 2 : 1) {
        length = kest_real_write(ours, sizeof(ours), 'g', digits, value);
        snprintf(theirs, sizeof(theirs), "%.*g", digits, value);
        without_noughts(theirs);
        if (strcmp(ours, theirs) != 0 || length != strlen(ours)) {
            say_text(digits, value, ours, theirs);
        }
    }
    read_text(theirs);
    length = kest_real_write(ours, sizeof(ours), 'a', -1, value);
    if (bits_of(strtod(ours, NULL)) != bits_of(value) ||
        length != strlen(ours)) {
        say("written in hexadecimal", ours, strtod(ours, NULL), value);
    }
    int wrote = kest_write_real(ours, sizeof(ours), value, narrow);
    double back = narrow ? (double)strtof(ours, NULL) : strtod(ours, NULL);
    if (back != value || (size_t)wrote != strlen(ours) ||
        strpbrk(ours, ".e") == NULL) {
        say("not read back", ours, back, value);
    }
    int digits = 0;
    int noughts = 0;
    for (const char *at = ours; *at != '\0' && *at != 'e'; at++) {
        if (*at >= '0' && *at <= '9' && (digits > 0 || *at != '0')) {
            digits++;
            noughts = *at == '0' ? noughts + 1 : 0;
        }
    }
    digits -= noughts;
    // A number written up to its point may say digits that it does not need.
    if (digits > 1 && digits <= most && strchr(ours, 'e') != NULL) {
        snprintf(theirs, sizeof(theirs), "%.*g", digits - 1, value);
        back = narrow ? (double)strtof(theirs, NULL) : strtod(theirs, NULL);
        if (back == value) {
            say("not the shortest", ours, back, value);
        }
    }
}

static uint64_t state = UINT64_C(0x9e3779b97f4a7c15);

// Marsaglia's xorshift64, multiplied as Sebastiano Vigna does in xorshift64*.
static uint64_t next(void) {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state * UINT64_C(0x2545f4914f6cdd1d);
}

static size_t digits_as_they_fall(char *into, size_t at) {
    size_t count = 1 + (size_t)(next() % 40);
    while (count-- > 0) {
        into[at++] = (char)('0' + next() % 10);
    }
    return at;
}

// What one number leaves over from another is what `fmod` says, which is exact
// in every C library, and it is not a number where that is not.
static void left_over(double left, double right) {
    double ours = kest_left_over(left, right);
    double theirs = fmod(left, right);
    if (ours != ours ? theirs == theirs : bits_of(ours) != bits_of(theirs)) {
        char text[64];
        snprintf(text, sizeof(text), "%a %% %a", left, right);
        say("left over", text, ours, theirs);
    }
}

int main(void) {
    static char text[LONGEST];
    for (size_t i = 0; i < sizeof(READ) / sizeof(READ[0]); i++) {
        read_text(READ[i]);
    }
    char *end = NULL;
    double none = kest_real_read("-nan", &end, false);
    if (bits_of(none) != UINT64_C(0x7ff8000000000000) || *end != '\0') {
        say("read", "-nan", none, none);
    }
    // 2^53 + 1 is half way between two numbers and goes to the even one, which
    // is down; a digit past the ones a reading keeps says that it is over.
    snprintf(text, sizeof(text), "9007199254740993%0900d1e-901", 0);
    read_as(text, 9007199254740994.0, false);
    snprintf(text, sizeof(text), "9007199254740993.%0900d", 0);
    read_as(text, 9007199254740992.0, false);
    snprintf(text, sizeof(text), "0.%01200d25e1200", 0);
    read_as(text, 0.25, false);

    static const double EDGES[] = {
        DBL_MAX, DBL_MIN, DBL_TRUE_MIN, 1.0,     3.0, 0.1, 9007199254740993.0,
        1e300,   0.0,     -7.5,         HUGE_VAL};
    for (size_t i = 0; i < sizeof(EDGES) / sizeof(EDGES[0]); i++) {
        for (size_t j = 0; j < sizeof(EDGES) / sizeof(EDGES[0]); j++) {
            left_over(EDGES[i], EDGES[j]);
            left_over(-EDGES[i], EDGES[j]);
        }
    }
    for (int i = 0; i < ROUNDS; i++) {
        double left = real_of(next());
        left_over(left, real_of(next()));
        // And one no further off than the numbers of a program are.
        left_over(left, left * ldexp(1.0 + (double)(next() % 1000) / 999.0,
                                     -(int)(next() % 64)));
    }

    for (uint64_t power = 0; power < 2047; power++) {
        for (uint64_t beside = 0; beside < 3; beside++) {
            uint64_t bits = (power << 52) + beside - 1;
            if (power > 0 || beside > 0) {
                write_real(real_of(bits), false);
            }
        }
    }
    for (int32_t power = -149; power < 128; power++) {
        write_real(ldexp(1.0, power), true);
        write_real((double)nextafterf((float)ldexp(1.0, power), 0.0f), true);
    }
    write_real((double)FLT_MAX, true);

    for (long i = 0; i < ROUNDS; i++) {
        double value = real_of(next());
        if (isfinite(value)) {
            write_real(value, false);
            if (fabs(value) < (double)FLT_MAX) {
                write_real((double)(float)value, true);
            }
        }
        value = (double)(int64_t)(next() % 2000001 - 1000000) / 1000.0;
        write_real(value, false);
        write_real((double)(float)value, true);

        size_t at = digits_as_they_fall(text, 0);
        text[at++] = '.';
        at = digits_as_they_fall(text, at);
        snprintf(text + at, sizeof(text) - at, "e%d",
                 (int)(next() % 700) - 380);
        read_text(text);

        // Half way between two `f32`, which an `f64` holds whole, cut off after
        // so many digits that it falls a little to one side of it. Read as an
        // `f64` first, most of these are the half itself.
        uint32_t single = (uint32_t)(next() % 0x7f7fffff);
        float low = 0.0f;
        memcpy(&low, &single, sizeof(low));
        value = ((double)low + (double)nextafterf(low, FLT_MAX)) / 2.0;
        // Which side is told by the digits, since Microsoft's `strtof` takes
        // some halves to the odd one.
        char whole[200];
        int kept = 12 + (int)(next() % 30);
        snprintf(whole, sizeof(whole), "%.160e", value);
        snprintf(text, sizeof(text), "%.*e", kept, value);
        size_t digits = (size_t)kept + 2;
        int side = memcmp(text, whole, digits);
        if (side == 0 && strspn(whole + digits, "0") < 160 - (size_t)kept) {
            side = -1;
        }
        if (strcmp(strchr(text, 'e'), strchr(whole, 'e')) != 0) {
            side = 1;
        }
        read_as(text,
                side == 0  ? (double)(float)value
                : side < 0 ? (double)low
                           : (double)nextafterf(low, FLT_MAX),
                true);

        // An odd whole number of fifty-four bits, half way between the even
        // ones beside it, with as many twos under it as still leave its digits
        // in sixty-four bits. Alone it goes to the one that is even once more,
        // and with a digit behind it to the one above.
        uint64_t half = (next() >> 11) | UINT64_C(1) << 53 | 1;
        double above = (double)(half + 1);
        double even = (half + 1) % 4 == 0 ? above : (double)(half - 1);
        int twos = (int)(next() % 5);
        for (int step = 0; step < twos; step++) {
            half *= 5;
        }
        at = (size_t)snprintf(text, sizeof(text), "%llu.",
                              (unsigned long long)half);
        snprintf(text + at, sizeof(text) - at, "0e-%d", twos);
        read_as(text, ldexp(even, -twos), false);
        snprintf(text + at, sizeof(text) - at, "%0*d1e-%d",
                 (int)(next() % 1000) + 1, 0, twos);
        read_as(text, ldexp(above, -twos), false);
    }
    if (wrong != 0) {
        printf("%lu numbers read or written wrong\n", wrong);
        return 1;
    }
    printf("numbers are read and written as they are\n");
    return 0;
}
