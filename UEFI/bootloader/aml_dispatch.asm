
aml_parse_one_object:
%if AML_TRACE_OPCODES
	; Trace limitee aux offsets AML proches de l'erreur observee.
	mov	rax, r14
	sub	rax, [aml_table_start]
	cmp	rax, 0xC330
	jb	aml_dbg_trace_skip
	cmp	rax, 0xC3A0
	jbe	aml_dbg_trace_active
	cmp	rax, 0x1C200
	jb	aml_dbg_trace_skip
	cmp	rax, 0x1C2D0
	ja	aml_dbg_trace_skip

aml_dbg_trace_active:

	lea	rdx, [aml_msg_opcode]
	call	print_str

	mov	rdx, r14
	sub	rdx, [aml_table_start]
	mov	ecx, 16
	call	print_hex

	lea	rdx, [aml_msg_bytes]
	call	print_str

	push	r12
	xor	r12d, r12d
aml_dbg_bytes:
	cmp	r12d, 4
	jae	aml_dbg_bytes_done

	mov	rax, r14
	add	rax, r12
	cmp	rax, r15
	jae	aml_dbg_oob

	movzx	edx, byte [r14 + r12]
	mov	ecx, 2
	call	print_hex
	jmp	aml_dbg_next

aml_dbg_oob:
	lea	rdx, [aml_msg_oob]
	call	print_str

aml_dbg_next:
	inc	r12d
	jmp	aml_dbg_bytes

aml_dbg_bytes_done:
	pop	r12
	lea	rdx, [newline]
	call	print_str

aml_dbg_trace_skip:
%endif

	call	aml_read_u8

	cmp	al, 0x10
	je	aml_do_scope

	cmp	al, 0x08
	je	aml_do_name

	cmp	al, 0x14
	je	aml_do_method

	cmp	al, 0x5B
	je	aml_handle_ext_op

	cmp	al, 0x06
	je	aml_do_alias

	cmp	al, 0x15
	je	aml_do_external

	cmp	al, 0x11
	je	aml_do_bufferstmt

	cmp	al, 0x12
	je	aml_do_packagestmt

	cmp	al, 0x13
	je	aml_do_varpackagestmt

	cmp	al, AML_IF_OP
	je	aml_do_if

	cmp	al, AML_ELSE_OP
	je	aml_do_else

	cmp	al, AML_WHILE_OP
	je	aml_do_while

	cmp	al, AML_NOOP_OP
	je	aml_do_noop

	cmp	al, AML_RETURN_OP
	je	aml_do_return

	cmp	al, AML_BREAK_OP
	je	aml_do_break

	cmp	al, 0x70
	je	aml_do_store

	; CreateBitField 8D / CreateByteField 8C / CreateWordField 8B /
	; CreateDWordField 8A / CreateQWordField 8F
	cmp	al, 0x8A
	jb	aml_nocf
	cmp	al, 0x8D
	jbe	aml_do_createfield
	cmp	al, 0x8F
	je	aml_do_createfield
aml_nocf:

	; ---- NEW : constantes isolees (Zero/One/Ones) entre deux declarations.
	;      Observe sur le vrai DSDT ASUS : octet 0x01 entre deux External.
	cmp	al, 0x00
	je	aml_do_const
	cmp	al, 0x01
	je	aml_do_const
	cmp	al, 0xFF
	je	aml_do_const

	; Constantes entieres AML : Byte, Word, DWord, QWord.
	cmp	al, 0x0A
	je	aml_do_integer_const
	cmp	al, 0x0B
	je	aml_do_integer_const
	cmp	al, 0x0C
	je	aml_do_integer_const
	cmp	al, 0x0E
	je	aml_do_integer_const
	; ---- fin NEW ----

	; ---- NEW (build F) : statements executables rencontres au niveau scope.
	;      On les CONSOMME (operandes lus, rien n'est execute) pour ne pas perdre
	;      le reste du scope. Meme principe que Store/CreateXField.
	cmp	al, 0x75                      ; Increment (SuperName)
	je	aml_do_incdec
	cmp	al, 0x76                      ; Decrement (SuperName)
	je	aml_do_incdec
	cmp	al, 0x86                      ; Notify (SuperName, TermArg)
	je	aml_do_notify
	call	aml_op_is_expr
	je	aml_do_stmt_expr
	; ---- fin NEW ----

	dec	r14
	jmp	aml_unsupported_opcode

; ZF=1 si al debute une expression que le lecteur de TermArg sait consommer :
; appel de methode / reference par nom, Local/Arg, binaires, DerefOf, SizeOf,
; Index, comparaisons logiques.
aml_op_is_expr:
	cmp	al, 0x5C
	je	aml_oie_yes
	cmp	al, 0x5E
	je	aml_oie_yes
	cmp	al, 0x2E
	je	aml_oie_yes
	cmp	al, 0x2F
	je	aml_oie_yes
	cmp	al, '_'
	je	aml_oie_yes
	cmp	al, 'A'
	jb	aml_oie_l
	cmp	al, 'Z'
	jbe	aml_oie_yes
aml_oie_l:
	cmp	al, 0x60
	jb	aml_oie_m
	cmp	al, 0x6E
	jbe	aml_oie_yes
aml_oie_m:
	cmp	al, 0x72
	je	aml_oie_yes
	cmp	al, 0x74
	je	aml_oie_yes
	cmp	al, 0x77
	je	aml_oie_yes
	cmp	al, 0x79
	jb	aml_oie_n
	cmp	al, 0x7F
	jbe	aml_oie_yes
aml_oie_n:
	cmp	al, 0x83
	je	aml_oie_yes
	cmp	al, 0x87
	je	aml_oie_yes
	cmp	al, 0x88
	je	aml_oie_yes
	cmp	al, 0x90
	jb	aml_oie_no
	cmp	al, 0x95
	jbe	aml_oie_yes
aml_oie_no:
	test	al, al                        ; al != 0 ici : ZF=0
	ret
aml_oie_yes:
	cmp	al, al                        ; ZF=1
	ret

aml_do_stmt_expr:
	dec	r14                           ; le dispatcher a deja avance d'un octet
	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject
	ret

aml_do_incdec:
	call	aml_skip_target
	ret

aml_do_notify:
	call	aml_skip_target
	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject
	ret

aml_do_const:
	push	rax
	lea	rdx, [aml_msg_const]
	call	print_str
	pop	rdx
	movzx	edx, dl
	mov	ecx, 2
	call	print_hex
	lea	rdx, [newline]
	call	print_str
	ret

; Consomme une constante entiere AML complete.
; Le dispatcher a deja avance r14 d'un octet.
aml_do_integer_const:
	dec	r14
	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject
	ret

aml_handle_ext_op:
	call	aml_read_u8

	cmp	al, 0x82
	je	aml_do_device

	cmp	al, 0x80
	je	aml_do_opregion

	cmp	al, 0x81
	je	aml_do_field

	cmp	al, 0x01
	je	aml_do_mutex

	cmp	al, 0x02
	je	aml_do_event

	cmp	al, 0x83
	je	aml_do_processor

	cmp	al, 0x84
	je	aml_do_powerresource

	cmp	al, 0x85
	je	aml_do_thermalzone

	cmp	al, 0x86
	je	aml_do_indexfield

	cmp	al, 0x87
	je	aml_do_bankfield

	; ---- NEW (build F) : Stall (5B 21) / Sleep (5B 22) : un TermArg, rien n'est execute ----
	cmp	al, 0x21
	je	aml_do_sleep
	cmp	al, 0x22
	je	aml_do_sleep

	sub	r14, 2
	jmp	aml_unsupported_ext_opcode

aml_do_sleep:
	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject
	ret
