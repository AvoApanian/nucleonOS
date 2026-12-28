bits 32
section .text.start
global _start
extern kernelMain
extern __bss_start
extern __bss_end
_start:
    cld
    mov edi, __bss_start
    mov ecx, __bss_end
    sub ecx, edi
    xor eax, eax
    rep stosb
    call kernelMain
.hang:
    hlt
    jmp .hang
