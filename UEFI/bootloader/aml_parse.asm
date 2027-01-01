;====================================================================
; aml_parse.asm - POINT D'ENTREE du parseur AML (index).
; Le code est reparti dans les fichiers ci-dessous, inclus dans l'ordre
; exact de l'ancien fichier unique (le binaire assemble est identique).
;   aml_driver.asm   aml_dump, aml_parse_table, chargement des SSDT
;   aml_reader.asm   lecture d'octets, PkgLength, entree/sortie de paquet
;   aml_termlist.asm boucle de term list + reprise sur erreur (aml_recover)
;   aml_dispatch.asm aml_parse_one_object, constantes, opcodes etendus 5B xx
;   aml_objects.asm  Scope/Device/.../Name/Buffer/Package
;   aml_fields.asm   OperationRegion et Field/IndexField/BankField
;   aml_control.asm  If/Else/While/Return/Store/CreateXField/Method
;   aml_names.asm    NameString (lecture, emission de chemin)
;   aml_termarg.asm  lecteur d'entier TermArg, resolution de noms, sauts
;====================================================================
%include "aml_driver.asm"
%include "aml_reader.asm"
%include "aml_termlist.asm"
%include "aml_dispatch.asm"
%include "aml_objects.asm"
%include "aml_fields.asm"
%include "aml_control.asm"
%include "aml_names.asm"
%include "aml_termarg.asm"
