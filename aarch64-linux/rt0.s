.data
.align 3
__free_list_head:
    .quad 0

.text
.global _start
.global panic
.global __qalloc
.global __qfree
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
