;====================================================================
; ec.asm - POINT D'ENTREE du module Embedded Controller (index).
; Inclus dans l'ordre exact de l'ancien fichier unique.
;   ec_main.asm     constantes, macros PS/PH, ec_run, ec_report, _CRS
;   ec_ecdt.asm     recherche et comparaison de l'ECDT
;   ec_regions.asm  regions et champs declares sous le device EC
;   ec_diag.asm     diagnostic du namespace (candidats, histogramme)
;   ec_read.asm     acces aux ports 0x62/0x66 (lecture seule)
;   ec_data.asm     messages (.data) et variables (.bss)
;====================================================================
%include "ec_main.asm"
%include "ec_ecdt.asm"
%include "ec_regions.asm"
%include "ec_diag.asm"
%include "ec_read.asm"
%include "ec_data.asm"
