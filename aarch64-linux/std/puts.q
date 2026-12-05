.global putsnum
.type putsnum, %function
putsnum:
    stp     x29, x30, [sp, #-48]!
    mov     x29, sp
                                                          // Buffer 32 byte di [sp, #16 .. #47], terminasi di sp + 47
    add     x1, sp, #47
    strb    wzr, [x1]
    sub     x1, x1, #1          // x1 = pointer cursor tulis (mulai dari sp + 46)

    mov     w2, #0              // w2 = flag negatif (0 = positif/nol, 1 = negatif)
    cmp     x0, #0
    b.ge    .Lpos
    mov     w2, #1
    neg     x0, x0              // x0 = |n|

.Lpos:
    mov     x3, #10
    cbnz    x0, .Ldigits
    mov     w4, #'0'
    strb    w4, [x1], #-1
    b       .Lsign

.Ldigits:
    cbz     x0, .Lsign
    udiv    x4, x0, x3          // x4 = x0 / 10
    msub    x5, x4, x3, x0      // x5 = x0 - (x4 * 10) = sisa bagi (0..9)
    add     w5, w5, #'0'
    strb    w5, [x1], #-1
    mov     x0, x4
    b       .Ldigits

.Lsign:
    cbz     w2, .Lwrite
    mov     w4, #'-'
    strb    w4, [x1], #-1

.Lwrite:
    add     x1, x1, #1          // x1 = pointer ke karakter pertama string
    add     x4, sp, #47         // x4 = akhir buffer (null terminator)
    sub     x2, x4, x1          // x2 = panjang byte yang dicetak

    mov     x0, #1              // fd = 1 (stdout)
    mov     x8, #64             // syscall write (AArch64 Linux)
    svc     #0

    ldp     x29, x30, [sp], #48
    ret
