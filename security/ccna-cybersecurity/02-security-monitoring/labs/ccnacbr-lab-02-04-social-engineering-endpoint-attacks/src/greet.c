/*
 * Lab 02-04: a deliberately unsafe program to observe a stack buffer overflow and the
 * protections that stop it. Build and run it only inside the lab VM.
 *
 *   gcc -O0 -o greet-protected greet.c                         (distribution defaults: stack protector, PIE, NX)
 *   gcc -O0 -fno-stack-protector -no-pie -o greet-unprotected greet.c
 *   ./greet-protected "$(python3 -c 'print("A"*64)')"
 */
#include <stdio.h>
#include <string.h>

static void greet(const char *name)
{
    char buf[16];          /* 16 bytes on the stack */
    strcpy(buf, name);     /* BUG: no length check - input longer than 15 characters overwrites the stack */
    printf("Hello, %s\n", buf);
}

int main(int argc, char **argv)
{
    if (argc != 2) {
        fprintf(stderr, "usage: %s NAME\n", argv[0]);
        return 1;
    }
    greet(argv[1]);
    puts("returned normally");
    return 0;
}
