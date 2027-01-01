
aml_do_if:
	call	aml_enter_package

	lea	rdx, [aml_msg_if]
	call	print_str

	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject

	lea	rdx, [newline]
	call	print_str

	call	aml_term_list_parse

	call	aml_leave_package
	ret

aml_do_else:
	call	aml_enter_package

	lea	rdx, [aml_msg_else]
	call	print_str

	call	aml_term_list_parse

	call	aml_leave_package
	ret

aml_do_while:
	call	aml_enter_package

	lea	rdx, [aml_msg_while]
	call	print_str

	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject

	lea	rdx, [newline]
	call	print_str

	call	aml_term_list_parse

	call	aml_leave_package
	ret

aml_do_noop:
	lea	rdx, [aml_msg_noop]
	call	print_str
	ret

aml_do_return:
	lea	rdx, [aml_msg_return]
	call	print_str

	cmp	r14, r15
	jae	aml_return_none

	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject

	lea	rdx, [newline]
	call	print_str
	ret

aml_return_none:
	lea	rdx, [newline]
	call	print_str
	ret

; Store (source TermArg, destination SuperName) au niveau d'un scope.
; Observe dans le DSDT ASUS : Scope (\_SB.PC00.I2C0) { Name.. Name.. Store (SDS0, I2CN) ... }
; On ne l'execute pas : on consomme les deux operandes pour garder le fil du scope.
aml_do_store:
	lea	rdx, [aml_msg_store]
	call	print_str
	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject
	call	aml_skip_target
	lea	rdx, [newline]
	call	print_str
	ret

; CreateXField (SourceBuff, Index, Name) : operandes consommes, nom non cree.
aml_do_createfield:
	lea	rdx, [aml_msg_createfield]
	call	print_str
	call	aml_skip_target               ; SourceBuff (nom / Local / Arg)
	call	aml_read_termarg_integer      ; ByteIndex / BitIndex
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject
	call	aml_skip_namestring           ; nom du champ
	lea	rdx, [newline]
	call	print_str
	ret

aml_do_break:
	lea	rdx, [aml_msg_break]
	call	print_str
	ret

aml_do_method:
	call	aml_enter_package

	lea	rdx, [aml_msg_method]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_METHOD          ; NEW
	call	aml_ns_define_log             ; NEW
	mov	[aml_tmp_idx], eax            ; NEW

	call	aml_read_u8

	; ---- NEW (remplace "and eax, 0x07") ----
	push	rax                           ; flags bruts
	mov	eax, [aml_tmp_idx]
	call	aml_ns_node_addr
	pop	rcx
	mov	[rax + AN_VALUE], rcx         ; flags complets
	mov	edx, ecx
	and	edx, 0x07
	mov	[rax + AN_AUX8], dl           ; argcount
	mov	[rax + AN_AUX_A], r14         ; body_start
	mov	[rax + AN_AUX_B], r15         ; body_end
	mov	eax, edx                      ; eax = argcount, comme avant
	; ---- fin NEW ----

	push	rax
	lea	rdx, [aml_msg_argcount]
	call	print_str
	pop	rdx

	mov	ecx, 2
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	lea	rdx, [aml_msg_bodyend]
	call	print_str

	mov	rdx, r15
	mov	ecx, 16
	call	print_hex

	lea	rdx, [newline]
	call	print_str

%if AML_PARSE_METHOD_BODY
	mov	ecx, [aml_tmp_idx]            ; NEW : le body vit dans le scope du METHOD
	call	aml_scope_enter_node
	call	aml_term_list_parse
	call	aml_scope_pop
%else
	mov	r14, r15
%endif

	call	aml_leave_package
	ret
