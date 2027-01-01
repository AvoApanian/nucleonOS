global efiMain
default rel

%include "config.inc"
%include "macros.inc"

section .text

; ---------------------------------------------------------------
; Point d'entree UEFI. Le code est reparti dans les fichiers inclus ci-dessous,
; dans l'ordre exact de l'ancien fichier unique :
;   efi_entry.asm    efiMain : init, console, log
;   acpi_rsdp.asm    recherche RSDP, validation, parcours XSDT
;   acpi_dsdt.asm    FACP, adresse et validation du DSDT, lancement du parse
;   acpi_errors.asm  etiquettes d'erreur ACPI
;   ui_input.asm     enter_ui, boucle clavier, defilement
;   ui_draw.asm      redraw_screen, bandeau, lignes de log
; Les modules ci-dessous suivent (parseur AML, namespace, EC, memoire...).
; ---------------------------------------------------------------
%include "efi_entry.asm"
%include "acpi_rsdp.asm"
%include "acpi_dsdt.asm"
%include "acpi_errors.asm"
%include "ui_input.asm"
%include "ui_draw.asm"

%include "logging.asm"
%include "aml_parse.asm"
%include "namespace.asm"
%include "aml_errors.asm"
%include "ec.asm"
%include "memmap.asm"
%include "data.asm"
%include "bss.asm"
