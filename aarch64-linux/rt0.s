.data
.align 3
__free_list_head:
    .quad 0

.text
.global _start
.global panic
.global __qalloc
.global __qfree
.global __qwipe
.global __qalloc_array
.global __qsys
.extern main

.text
_start:
    ldr x0, [sp]
    add x1, sp, #8

    bl main

    mov w8, #93
    svc #0

// Fatal exit (status 1)
panic:
    cbz     x0, .Lpanic_exit
    mov     x1, x0
    mov     x2, #0
.Lstrlen_loop:
    ldrb    w3, [x1, x2]
    cbz     w3, .Lstrlen_done
    add     x2, x2, #1
    b       .Lstrlen_loop
.Lstrlen_done:
    cbz     x2, .Lpanic_exit
    mov     x8, #64
    mov     x0, #2
    svc     #0
.Lpanic_exit:
    mov     x8, #93
    mov     x0, #1
    svc     #0

__qalloc_array:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    sub sp, sp, #176
    str w0, [sp, #0]
    str w1, [sp, #8]
.L__qalloc_array_entry:
    add x9, sp, #152
    str x9, [sp, #16]
    ldr w9, [sp, #0]
    ldr x10, [sp, #16]
    str w9, [x10]
    add x9, sp, #156
    str x9, [sp, #24]
    ldr w9, [sp, #8]
    ldr x10, [sp, #24]
    str w9, [x10]
    add x9, sp, #160
    str x9, [sp, #32]
    movz w9, #8
    ldr w10, [sp, #0]
    mul w9, w9, w10
    str w9, [sp, #40]
    ldr w0, [sp, #40]
    bl __qalloc
    str x0, [sp, #48]
    ldr x9, [sp, #48]
    str x9, [sp, #56]
    ldr x9, [sp, #56]
    ldr x10, [sp, #32]
    str x9, [x10]
    add x9, sp, #168
    str x9, [sp, #64]
    movz w9, #0
    ldr x10, [sp, #64]
    str w9, [x10]
    b .L__qalloc_array_t7_while_cond
.L__qalloc_array_t7_while_cond:
    ldr x10, [sp, #64]
    ldr w9, [x10]
    str w9, [sp, #72]
    ldr w9, [sp, #72]
    ldr w10, [sp, #0]
    cmp w9, w10
    cset w9, lt
    str w9, [sp, #80]
    ldr w9, [sp, #80]
    cmp w9, #0
    b.ne .L__qalloc_array_t8_while_body
    b .L__qalloc_array_t9_while_end
.L__qalloc_array_t8_while_body:
    ldr w0, [sp, #8]
    bl __qalloc
    str x0, [sp, #88]
    ldr x9, [sp, #88]
    str x9, [sp, #96]
    ldr x10, [sp, #32]
    ldr x9, [x10]
    str x9, [sp, #104]
    ldr x10, [sp, #64]
    ldr w9, [x10]
    str w9, [sp, #112]
    ldr x10, [sp, #104]
    ldr x11, [sp, #112]
    movz x12, #8
    mul x11, x11, x12
    add x9, x10, x11
    str x9, [sp, #120]
    ldr x9, [sp, #96]
    ldr x10, [sp, #120]
    str x9, [x10]
    ldr x10, [sp, #64]
    ldr w9, [x10]
    str w9, [sp, #128]
    ldr w9, [sp, #128]
    movz w10, #1
    add w9, w9, w10
    str w9, [sp, #136]
    ldr w9, [sp, #136]
    ldr x10, [sp, #64]
    str w9, [x10]
    b .L__qalloc_array_t7_while_cond
.L__qalloc_array_t9_while_end:
    ldr x10, [sp, #32]
    ldr x9, [x10]
    str x9, [sp, #144]
    ldr x0, [sp, #144]
    add sp, sp, #176
    ldp x29, x30, [sp], #16
    ret

__qsys:
    // Sesuai ABI, x0-x5 sudah membawa argumen pertama sampai keenam.
    // Kita pindahkan nomor syscall dari x0 ke x8, lalu geser argumen jika perlu,
    // atau gunakan konvensi bahwa pemanggil menaruh n di x0 dan arg di x1-x6.
    // Model standar: x0 = syscall_number, x1..x6 = args
    mov     x8, x0          // Simpan nomor syscall ke x8
    mov     x0, x1          // Geser arg1 ke x0
    mov     x1, x2          // Geser arg2 ke x1
    mov     x2, x3          // Geser arg3 ke x2
    mov     x3, x4          // Geser arg4 ke x3
    mov     x4, x5          // Geser arg5 ke x4
    mov     x5, x6          // Geser arg6 ke x5
    svc     #0              // Panggil kernel
    ret         

// Alokasi heap (free-list + brk expand)
__qalloc:
    stp     x19, x20, [sp, #-32]!
    stp     x21, x30, [sp, #16]
    cmp     x0, #0
    ble     .Lalloc_fail

    add     x19, x0, #15
    and     x19, x19, #-16      // Aligned size

    adrp    x20, __free_list_head
    add     x20, x20, :lo12:__free_list_head
    mov     x21, x20
    ldr     x0, [x20]

.Lsearch_loop:
    cbz     x0, .Lexpand_heap
    ldr     x1, [x0]
    cmp     x1, x19
    b.ge    .Lfound_block
    add     x21, x0, #8
    ldr     x0, [x0, #8]
    b       .Lsearch_loop

.Lfound_block:
    ldr     x2, [x0, #8]
    str     x2, [x21]
    str     xzr, [x0, #8]
    add     x0, x0, #16         // Return payload ptr
    b       .Lalloc_done

.Lexpand_heap:
    add     x20, x19, #16       // Size + header
    mov     x8, #214            // Syscall brk(0)
    mov     x0, #0
    svc     #0
    cbz     x0, .Lalloc_fail

    mov     x21, x0
    add     x2, x21, x20
    mov     x8, #214            // Syscall brk(new_break)
    mov     x0, x2
    svc     #0
    cmp     x0, x2
    b.ne    .Lalloc_fail

    str     x19, [x21]
    str     xzr, [x21, #8]
    add     x0, x21, #16        // Return payload ptr
    b       .Lalloc_done

.Lalloc_fail:
    mov     x0, #0              // Return NULL (0)

.Lalloc_done:
    ldp     x21, x30, [sp, #16]
    ldp     x19, x20, [sp], #32
    ret

// Dealokasi heap (kembalikan ke free list)
__qfree:
    cbz     x0, .Lfree_done
    sub     x0, x0, #16         // Mundur ke header
    adrp    x1, __free_list_head
    add     x1, x1, :lo12:__free_list_head
    ldr     x2, [x1]
    str     x2, [x0, #8]
    str     x0, [x1]
.Lfree_done:
    ret

__qwipe:
    cbz     x0, .Lwipe_done
    cmp     x1, #0
    ble     .Lwipe_done
    
    mov     x2, x0          // x2 = pointer tujuan
    mov     x3, x1          // x3 = ukuran byte

.Lwipe_loop:
    strb    wzr, [x2], #1   // Simpan zero byte ke [x2], lalu increment pointer
    subs    x3, x3, #1      // Kurangi counter ukuran
    b.ne    .Lwipe_loop

.Lwipe_done:
    ret

