
aml_read_termarg_integer:
	; Initialisation uniquement pour un appel independant.
	cmp	dword [aml_ti_call_depth], 0
	jne	aml_ti_reader_nested

	mov	byte [aml_error], 0
	mov	dword [aml_ti_depth], 0

aml_ti_reader_nested:
	inc	dword [aml_ti_call_depth]
	call	aml_read_termarg_integer_impl
	dec	dword [aml_ti_call_depth]
	ret

; Implementation du lecteur. Les appels recursifs utilisent
; toujours le wrapper aml_read_termarg_integer.
aml_read_termarg_integer_impl:
	cmp	r14, r15
	jae	aml_ti_truncated

	movzx	eax, byte [r14]

	cmp	al, 0x00
	je	aml_ti_zero

	cmp	al, 0x01
	je	aml_ti_one

	cmp	al, 0xFF
	je	aml_ti_ones

	cmp	al, 0x0A
	je	aml_ti_byte

	cmp	al, 0x0B
	je	aml_ti_word

	cmp	al, 0x0C
	je	aml_ti_dword

	cmp	al, 0x0E
	je	aml_ti_qword

	; ---- NEW : reference par nom (ex: OperationRegion (X, SystemMemory, PNVB, PNVL)) ----
	cmp	al, 0x5C
	je	aml_ti_name
	cmp	al, 0x5E
	je	aml_ti_name
	cmp	al, 0x2E
	je	aml_ti_name
	cmp	al, 0x2F
	je	aml_ti_name
	cmp	al, '_'
	je	aml_ti_name
	cmp	al, 'A'
	jb	aml_ti_notname
	cmp	al, 'Z'
	jbe	aml_ti_name
aml_ti_notname:
	; ---- build 4 : Local/Arg, logiques, DerefOf/SizeOf, CondRefOf ----
	cmp	al, 0x60
	jb	aml_ti_chk_ext
	cmp	al, 0x6E
	jbe	aml_ti_localarg
aml_ti_chk_ext:
	cmp	al, 0x5B
	je	aml_ti_extop
	cmp	al, 0x92                      ; LNot (aussi LNotEqual/LLessEqual/LGreaterEqual : 92 93..95)
	je	aml_ti_unary
	cmp	al, 0x83                      ; DerefOf
	je	aml_ti_unary
	cmp	al, 0x87                      ; SizeOf
	je	aml_ti_unary
	cmp	al, 0x88                      ; Index (2 operandes + target = meme forme que binop)
	je	aml_ti_binop
	cmp	al, 0x90                      ; LAnd
	je	aml_ti_logic2
	cmp	al, 0x91                      ; LOr
	je	aml_ti_logic2
	cmp	al, 0x93                      ; LEqual
	jb	aml_ti_chk_binop
	cmp	al, 0x95                      ; LGreater / LLess
	jbe	aml_ti_logic2
aml_ti_chk_binop:
	; ---- NEW : expressions binaires Add/Subtract/Multiply/Shift/And/Or/... ----
	cmp	al, 0x72
	je	aml_ti_binop
	cmp	al, 0x74
	je	aml_ti_binop
	cmp	al, 0x77
	je	aml_ti_binop
	cmp	al, 0x79
	jb	aml_ti_fail
	cmp	al, 0x7F
	jbe	aml_ti_binop

aml_ti_fail:
	mov	byte [aml_error], 1
	xor	eax, eax
	ret

aml_ti_name:
	call	aml_name_string_read
	call	aml_ti_resolve_name
	cmp	eax, AML_NODE_NONE
	je	aml_ti_name_done
	call	aml_ns_node_addr
	cmp	byte [rax + AN_TYPE], AML_NODE_ALIAS
	jne	aml_ti_noalias
	mov	eax, [rax + AN_VALUE]
	cmp	eax, AML_NODE_NONE
	je	aml_ti_name_done
	call	aml_ns_node_addr
aml_ti_noalias:
	cmp	byte [rax + AN_TYPE], AML_NODE_METHOD
	jne	aml_ti_name_done

	movzx	eax, byte [rax + AN_AUX8]
	push	rax
aml_ti_method_args:
	cmp	dword [rsp], 0
	je	aml_ti_method_done
	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_ti_method_done
	dec	dword [rsp]
	jmp	aml_ti_method_args
aml_ti_method_done:
	pop	rax
aml_ti_name_done:
	xor	eax, eax
	ret

; Resout le NameString deja decode dans aml_path_*.
; eax = index du node ou AML_NODE_NONE.
aml_ti_resolve_name:
	mov	eax, [aml_path_count]
	test	eax, eax
	jz	aml_ti_resolve_missing
	mov	[aml_ti_resolve_count], eax
	mov	dword [aml_ti_resolve_i], 0

	; Les noms absolus et avec prefixe parent ont un depart explicite.
	cmp	byte [aml_path_root], 0
	jne	aml_ti_resolve_exact
	cmp	dword [aml_path_up], 0
	jne	aml_ti_resolve_exact

	; Nom relatif : chercher le premier segment dans le scope courant,
	; puis remonter les parents jusqu'a trouver une correspondance.
	mov	eax, [aml_current_node]
	mov	[aml_ti_resolve_parent], eax
aml_ti_resolve_search:
	lea	rsi, [aml_path_segs]
	mov	ecx, [aml_ti_resolve_parent]
	call	aml_ns_lookup_child
	cmp	eax, AML_NODE_NONE
	jne	aml_ti_resolve_first_found

	mov	eax, [aml_ti_resolve_parent]
	test	eax, eax
	jz	aml_ti_resolve_missing
	call	aml_ns_node_addr
	mov	eax, [rax + AN_PARENT]
	mov	[aml_ti_resolve_parent], eax
	jmp	aml_ti_resolve_search

aml_ti_resolve_first_found:
	mov	[aml_ti_resolve_node], eax
	mov	dword [aml_ti_resolve_i], 1
	jmp	aml_ti_resolve_descend

; Chemin absolu ou prefixe ^ : pas de recherche ascendante.
aml_ti_resolve_exact:
	call	aml_ns_resolve_start
	mov	[aml_ti_resolve_parent], eax

aml_ti_resolve_exact_loop:
	mov	eax, [aml_ti_resolve_i]
	cmp	eax, [aml_ti_resolve_count]
	jae	aml_ti_resolve_exact_done
	lea	rsi, [rel aml_path_segs]
	lea	rsi, [rsi + rax*4]
	mov	ecx, [aml_ti_resolve_parent]
	call	aml_ns_lookup_child
	cmp	eax, AML_NODE_NONE
	je	aml_ti_resolve_missing
	mov	[aml_ti_resolve_parent], eax
	inc	dword [aml_ti_resolve_i]
	jmp	aml_ti_resolve_exact_loop

aml_ti_resolve_exact_done:
	mov	eax, [aml_ti_resolve_parent]
	ret

aml_ti_resolve_descend:
	mov	eax, [aml_ti_resolve_i]
	cmp	eax, [aml_ti_resolve_count]
	jae	aml_ti_resolve_descend_done
	lea	rsi, [rel aml_path_segs]
	lea	rsi, [rsi + rax*4]
	mov	ecx, [aml_ti_resolve_node]
	call	aml_ns_lookup_child
	cmp	eax, AML_NODE_NONE
	je	aml_ti_resolve_missing
	mov	[aml_ti_resolve_node], eax
	inc	dword [aml_ti_resolve_i]
	jmp	aml_ti_resolve_descend

aml_ti_resolve_descend_done:
	mov	eax, [aml_ti_resolve_node]
	ret

aml_ti_resolve_missing:
	mov	eax, AML_NODE_NONE
	ret

aml_ti_binop:
	mov	edx, [aml_ti_depth]
	cmp	edx, 16
	jae	aml_ti_fail
	inc	edx
	mov	[aml_ti_depth], edx
	inc	r14                           ; opcode
	call	aml_read_termarg_integer      ; operande 1
	cmp	byte [aml_error], 0
	jne	aml_ti_binop_out
	call	aml_read_termarg_integer      ; operande 2
	cmp	byte [aml_error], 0
	jne	aml_ti_binop_out
	call	aml_skip_target
aml_ti_binop_out:
	dec	dword [aml_ti_depth]
	xor	eax, eax
	ret

aml_ti_localarg:                      ; Local0-7 / Arg0-6 : 1 octet
	inc	r14
	xor	eax, eax
	ret

aml_ti_unary:                         ; 1 operande
	mov	edx, [aml_ti_depth]
	cmp	edx, 16
	jae	aml_ti_fail
	inc	edx
	mov	[aml_ti_depth], edx
	inc	r14
	call	aml_read_termarg_integer
	jmp	aml_ti_binop_out

aml_ti_logic2:                        ; 2 operandes, pas de target
	mov	edx, [aml_ti_depth]
	cmp	edx, 16
	jae	aml_ti_fail
	inc	edx
	mov	[aml_ti_depth], edx
	inc	r14
	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_ti_binop_out
	call	aml_read_termarg_integer
	jmp	aml_ti_binop_out

aml_ti_extop:                         ; 5B xx : seulement CondRefOf (5B 12 SuperName Target)
	mov	rcx, 2
	call	aml_require
	cmp	byte [r14 + 1], 0x12
	jne	aml_ti_fail
	add	r14, 2
	call	aml_skip_target               ; SuperName
	call	aml_skip_target               ; Target
	xor	eax, eax
	ret

; Target : NullName (0x00), Local/Arg (0x60-0x6E) ou NameString
aml_skip_target:
	cmp	r14, r15
	jae	aml_error_truncated
	movzx	eax, byte [r14]
	test	al, al
	jz	aml_skip_target_1
	cmp	al, 0x60
	jb	aml_skip_namestring
	cmp	al, 0x6E
	ja	aml_skip_namestring
aml_skip_target_1:
	inc	r14
	ret

; saute un NameString sans rien afficher ni toucher aml_name_buf / aml_path_*
aml_skip_namestring:
	cmp	r14, r15
	jae	aml_error_truncated
	cmp	byte [r14], 0x5C
	jne	aml_sns_caret
	inc	r14
	jmp	aml_sns_seg
aml_sns_caret:
	cmp	byte [r14], 0x5E
	jne	aml_sns_seg
	inc	r14
	cmp	r14, r15
	jae	aml_error_truncated
	jmp	aml_sns_caret
aml_sns_seg:
	cmp	r14, r15
	jae	aml_error_truncated
	movzx	eax, byte [r14]
	cmp	al, 0x00
	je	aml_sns_null
	cmp	al, 0x2E
	je	aml_sns_dual
	cmp	al, 0x2F
	je	aml_sns_multi
	mov	rcx, 4
	call	aml_require
	add	r14, 4
	ret
aml_sns_null:
	inc	r14
	ret
aml_sns_dual:
	inc	r14
	mov	rcx, 8
	call	aml_require
	add	r14, 8
	ret
aml_sns_multi:
	inc	r14
	call	aml_read_u8
	test	eax, eax
	jz	aml_error_bad_name
	shl	eax, 2
	mov	ecx, eax
	call	aml_require
	add	r14, rcx
	ret
; ---- fin NEW ----

aml_ti_truncated:
	mov	byte [aml_error], 1
	xor	eax, eax
	ret

aml_ti_zero:
	inc	r14
	xor	eax, eax
	ret

aml_ti_one:
	inc	r14
	mov	eax, 1
	ret

aml_ti_ones:
	inc	r14
	mov	rax, -1
	ret

aml_ti_byte:
	inc	r14
	call	aml_read_u8
	ret

aml_ti_word:
	inc	r14
	call	aml_read_u16
	ret

aml_ti_dword:
	inc	r14
	call	aml_read_u32
	ret

aml_ti_qword:
	inc	r14
	call	aml_read_u64
	ret
