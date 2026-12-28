ENTRY(_start)
SECTIONS
{
    . = 0x10000;
    .text : ALIGN(4096)
    {
        *(.text.start)
        *(.text*)
    }
    .rodata : ALIGN(4096) { *(.rodata*) }
    .data   : ALIGN(4096) { *(.data*) }
    .bss    : ALIGN(4096)
    {
        __bss_start = .;
        *(.bss*)
        *(COMMON)
        __bss_end = .;
    }
    ASSERT(__bss_end <= 0x80000, "kernel trop gros : la bss touche la pile")
}
