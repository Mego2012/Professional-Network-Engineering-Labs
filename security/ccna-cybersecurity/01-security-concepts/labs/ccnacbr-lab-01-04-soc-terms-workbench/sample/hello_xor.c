/* Lab ccnacbr-lab-01-04: benign program for a first look at reverse engineering.
 * It decodes and prints a short message. The message is stored XOR-encoded so that
 * `strings` cannot see it; a disassembler or debugger reveals the key and the loop. */
#include <stdio.h>

static const unsigned char msg[] = {0x16, 0x3b, 0x38, 0x7a, 0x29, 0x3b, 0x37, 0x2a, 0x36, 0x3f, 0x7a, 0x3e,
                                    0x3f, 0x39, 0x35, 0x3e, 0x3f, 0x3e, 0x60, 0x7a, 0x32, 0x3f, 0x36, 0x36,
                                    0x35, 0x7a, 0x3b, 0x34, 0x3b, 0x36, 0x23, 0x29, 0x2e};
#define KEY 0x5A

int main(void) {
    char out[sizeof msg + 1];
    for (unsigned i = 0; i < sizeof msg; i++)
        out[i] = (char)(msg[i] ^ KEY);
    out[sizeof msg] = '\0';
    puts(out);
    return 0;
}
