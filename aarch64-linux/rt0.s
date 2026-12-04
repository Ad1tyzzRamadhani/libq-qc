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

// Alokasi Array of Pointers: __qalloc_array(dim, elem_size)
// Input:  x0 = jumlah dimensi/elemen (dim)
//         x1 = ukuran byte per elemen (elem_size)
// Output: x0 = pointer ke array pointer utama (T**) atau 0 jika gagal
__qalloc_array:
    // Simpan register callee-saved yang akan digunakan
    stp     x19, x20, [sp, #-48]!
    stp     x21, x22, [sp, #16]
    stp     x23, x30, [sp, #32]

    // Validasi parameter: jika dim == 0 atau elem_size == 0, gagal
    cbz     x0, .Larray_alloc_fail
    cbz     x1, .Larray_alloc_fail

    mov     x19, x0             // x19 = dim (jumlah elemen)
    mov     x20, x1             // x20 = elem_size (ukuran per elemen)

    // 1. Alokasi wadah pointer utama: ukuran = sizeof(ptr) * dim = 8 * dim
    // Kita panggil logika alokasi dengan menghitung (dim * 8)
    mov     x0, x19
    lsl     x0, x0, #3          // x0 = dim * 8 (ukuran wadah pointer)
    bl      __qalloc            // Panggil __qalloc standar
    cbz     x0, .Larray_alloc_fail

    mov     x21, x0             // x21 = pointer wadah utama (void**)
    mov     x22, #0             // x22 = counter loop (i = 0)

.Larray_loop:
    cmp     x22, x19
    b.ge    .Larray_alloc_done

    // Alokasi memori untuk elemen ke-i: __qalloc(elem_size)
    mov     x0, x20
    bl      __qalloc
    cbz     x0, .Larray_alloc_fail // (Opsional: bisa tambahkan cleanup jika ingin robust)

    // Simpan pointer elemen ke dalam wadah utama: arr[i] = element_ptr
    str     x0, [x21, x22, lsl #3]

    // Increment counter
    add     x22, x22, #1
    b       .Larray_loop

.Larray_alloc_done:
    mov     x0, x21             // Kembalikan pointer wadah utama di x0
    b       .Larray_exit

.Larray_alloc_fail:
    mov     x0, #0              // Return NULL (0)

.Larray_exit:
    ldp     x23, x30, [sp, #32]
    ldp     x21, x22, [sp, #16]
    ldp     x19, x20, [sp], #48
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

