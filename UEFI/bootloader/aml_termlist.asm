
aml_term_list_parse:
	mov	eax, [aml_rec_depth]
	cmp	eax, AML_REC_MAX
	jae	aml_error_recursion
	lea	r10, [aml_rec_rsp]
	mov	[r10 + rax*8], rsp
	lea	r10, [aml_rec_end]
	mov	[r10 + rax*8], r15
	mov	edx, [aml_pkg_depth]
	lea	r10, [aml_rec_pkgdepth]
	mov	[r10 + rax*4], edx
	mov	edx, [aml_scope_depth]
	lea	r10, [aml_rec_scope]
	mov	[r10 + rax*4], edx
	mov	edx, [aml_current_node]
	lea	r10, [aml_rec_node]
	mov	[r10 + rax*4], edx
	inc	eax
	mov	[aml_rec_depth], eax

aml_tlp_loop:
	cmp	r14, r15
	jae	aml_tlp_done

	mov	eax, [aml_rec_depth]
	lea	r10, [aml_rec_obj]
	mov	[r10 + rax*8 - 8], r14

	push	r15
	mov	eax, [aml_pkg_depth]
	push	rax
	push	r14
	call	aml_parse_one_object
	pop	rax
	pop	rcx
	pop	rdx

	cmp	r14, rax
	jbe	aml_error_no_progress

	cmp	r15, rdx
	jne	aml_error_desync

	cmp	ecx, [aml_pkg_depth]
	jne	aml_error_desync

	cmp	r14, r15
	ja	aml_error_desync

	call	aml_check_redraw

	jmp	aml_tlp_loop

aml_tlp_done:
	call	aml_check_redraw
	dec	dword [aml_rec_depth]
	ret

aml_recover:
	mov	eax, [aml_rec_depth]
	test	eax, eax
	jz	aml_recover_abort
	mov	ecx, [aml_err_count]
	cmp	ecx, AML_ERR_MAX
	jae	aml_recover_abort
	test	ecx, ecx
	jnz	aml_rec_notfirst
	mov	rdx, [aml_error_offset]
	mov	[aml_first_err_off], rdx
	mov	rdx, [aml_table_start]
	mov	[aml_first_err_base], rdx
	mov	edx, [aml_cur_table]
	mov	[aml_first_err_tbl], edx
	mov	dl, [aml_error_kind]
	mov	[aml_first_err_kind], dl
aml_rec_notfirst:
	; journal des 32 premieres erreurs (affiche en fin de log par err_recap)
	cmp	ecx, 32
	jae	aml_rec_nolog
	mov	r10d, ecx
	shl	r10, 5
	lea	r11, [aml_errlog]
	add	r11, r10
	mov	rdx, [aml_error_offset]
	mov	[r11], rdx
	mov	rdx, [aml_table_start]
	mov	[r11 + 8], rdx
	mov	edx, [aml_cur_table]
	mov	[r11 + 16], edx
	movzx	edx, byte [aml_error_kind]
	mov	[r11 + 20], edx
	mov	edx, [aml_current_node]       ; scope / objet courant au moment de l'erreur
	mov	[r11 + 24], edx
aml_rec_nolog:
	inc	dword [aml_err_count]

	dec	eax
	mov	[aml_rec_idx], eax

	lea	r10, [aml_rec_end]
	mov	r8, [r10 + rax*8]
	lea	r10, [aml_rec_pkgdepth]
	mov	edx, [r10 + rax*4]
	lea	r10, [aml_rec_obj]
	mov	rsi, [r10 + rax*8]

	mov	rdi, r8
	mov	ecx, [aml_pkg_depth]
	sub	ecx, edx
	jbe	aml_rec_have_end
	cmp	ecx, 1
	jne	aml_rec_deeper
	mov	rdi, r15
	jmp	aml_rec_have_end
aml_rec_deeper:
	lea	r10, [aml_pkg_stack]
	lea	eax, [rdx + 1]
	mov	rdi, [r10 + rax*8]
aml_rec_have_end:
	cmp	rdi, rsi
	jbe	aml_rec_use_encl
	cmp	rdi, r8
	jbe	aml_rec_end_ok
aml_rec_use_encl:
	mov	rdi, r8
aml_rec_end_ok:
	mov	[aml_rec_resume], rdi

	lea	rdx, [aml_msg_rec_kind]
	call	print_str
	movzx	edx, byte [aml_error_kind]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [aml_msg_rec_at]
	call	print_str
	mov	rdx, [aml_error_offset]
	sub	rdx, [aml_table_start]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [aml_msg_rec_resume]
	call	print_str
	mov	rdx, [aml_rec_resume]
	sub	rdx, [aml_table_start]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [newline]
	call	print_str

	mov	eax, [aml_rec_idx]
	lea	r10, [aml_rec_rsp]
	mov	rsp, [r10 + rax*8]
	lea	r10, [aml_rec_end]
	mov	r15, [r10 + rax*8]
	lea	r10, [aml_rec_pkgdepth]
	mov	edx, [r10 + rax*4]
	mov	[aml_pkg_depth], edx
	lea	r10, [aml_rec_scope]
	mov	edx, [r10 + rax*4]
	mov	[aml_scope_depth], edx
	lea	r10, [aml_rec_node]
	mov	edx, [r10 + rax*4]
	mov	[aml_current_node], edx
	mov	r14, [aml_rec_resume]
	mov	byte [aml_error], 0
	mov	dword [aml_ti_depth], 0
	mov	dword [aml_ti_call_depth], 0
	inc	eax
	mov	[aml_rec_depth], eax
	jmp	aml_tlp_loop

aml_recover_abort:
	jmp	enter_ui
