.global putsnum
.type putsnum, %function

.global putschar
.type putschar, %function

.global puts
.type puts, %function

.global putsf
.type putsf, %function

// ==========================================
// 1. putsnum(int64_t n)
// Mencetak angka bulat bertanda (integer)
// ==========================================
putsnum:
    stp     x29, x30, [sp, #-48]!
    mov     x29, sp
    
    add     x1, sp, #47
    strb    wzr, [x1]
    sub     x1, x1, #1          // x1 = pointer cursor tulis

    mov     w2, #0              // w2 = flag negatif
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
    msub    x5, x4, x3, x0      // x5 = sisa bagi (0..9)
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
    sub     x2, x4, x1          // x2 = panjang byte

    mov     x0, #1              // fd = 1 (stdout)
    mov     x8, #64             // syscall write
    svc     #0

    ldp     x29, x30, [sp], #48
    ret


// ==========================================
// 2. putschar(char c)
// Mencetak satu karakter tunggal ke stdout
// Karakter diterima lewat register w0 / x0
// ==========================================
putschar:
    stp     x29, x30, [sp, #-16]!
    mov     x29, sp

    strb    w0, [sp, #8]        // Simpan karakter di stack
    add     x1, sp, #8          // x1 = pointer ke karakter
    mov     x2, #1              // panjang = 1 byte
    mov     x0, #1              // fd = 1 (stdout)
    mov     x8, #64             // syscall write
    svc     #0

    ldp     x29, x30, [sp], #16
    ret


// ==========================================
// 3. puts(const char* str)
// Mencetak string null-terminated (char*)
// Alamat string diterima lewat x0
// ==========================================
puts:
    stp     x29, x30, [sp, #-16]!
    mov     x29, sp

    mov     x1, x0              // x1 = pointer string awal
    mov     x2, #0              // x2 = hitungan panjang string (length)

.Lstrlen_loop:
    ldrb    w3, [x1, x2]
    cbz     w3, .Lstrlen_done
    add     x2, x2, #1
    b       .Lstrlen_loop

.Lstrlen_done:
    cbz     x2, .Lputs_done     // Jika kosong, langsung selesai
    mov     x0, #1              // fd = 1 (stdout)
    mov     x8, #64             // syscall write
    svc     #0

.Lputs_done:
    ldp     x29, x30, [sp], #16
    ret


// ==========================================
// 4. putsf(float f / double f)
// Mencetak angka pecahan sederhana (floating-point)
// Nilai diterima lewat register SIMD/FP (s0 atau d0)
// ==========================================
putsf:
    stp     x29, x30, [sp, #-48]!
    mov     x29, sp

    // Konversi float/double (d0) ke integer bagian bulat (truncation)
    fcvtzs  x0, d0              
    
    // Cetak bagian bulat menggunakan logika putsnum
    // (Kita simpan d0 terlebih dahulu ke stack agar aman dari overwrite)
    str     d0, [sp, #16]
    bl      putsnum

    // Cetak tanda titik '.' sebagai pemisah desimal
    mov     w0, #'.'
    bl      putschar

    // Ambil kembali nilai float d0, lalu ambil 2 digit di belakang koma
    ldr     d0, [sp, #16]
    fcvtzs  x1, d0              // x1 = bagian bulat
    scvtf   d1, x1              // d1 = (float)bagian bulat
    fsub    d2, d0, d1          // d2 = bagian pecahan (f - bagian_bulat)
    
    // Ambil nilai absolut pecahan jika negatif
    fcmp    d2, #0.0
    b.ge    .Lpos_frac
    fneg    d2, d2
.Lpos_frac:

    // Kalikan 100 untuk mendapatkan 2 digit desimal
    mov     x3, #100
    scvtf   d3, x3
    fmul    d2, d2, d3
    fcvtzs  x0, d2              // x0 = nilai pecahan * 100 (bulat)

    // Pastikan berada di rentang 0-99
    mov     x3, #100
    udiv    x4, x0, x3
    msub    x0, x4, x3, x0      // x0 = x0 % 100

    // Jika hasil kali < 10, cetak '0' di depan (padding)
    cmp     x0, #10
    b.ge    .Lprint_frac_val
    mov     x1, x0              // simpan x0 sementara
    mov     w0, #'0'
    bl      putschar
    mov     x0, x1

.Lprint_frac_val:
    bl      putsnum

    ldp     x29, x30, [sp], #48
    ret
