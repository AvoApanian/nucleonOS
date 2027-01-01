
aml_name_string_read:
	push	rdi
	push	r11

	mov	dword [aml_path_count], 0     ; NEW
	mov	dword [aml_path_up], 0        ; NEW
	mov	byte [aml_path_root], 0       ; NEW

	lea	rdi, [aml_name_buf]
	lea	r11, [aml_name_buf]
	add	r11, (NAME_BUF_WORDS - 1) * 2

	cmp	r14, r15
	jae	aml_ns_truncated

	cmp	byte [r14], 0x5C
	jne	aml_ns_check_parent

	call	aml_ns_emit_lit_bs
	mov	byte [aml_path_root], 1       ; NEW
	inc	r14

	jmp	aml_ns_segpath

aml_ns_check_parent:
	cmp	byte [r14], 0x5E
	jne	aml_ns_segpath

aml_ns_parent_loop:
	call	aml_ns_emit_lit_caret
	inc	dword [aml_path_up]           ; NEW
	inc	r14

	cmp	r14, r15
	jae	aml_ns_truncated

	cmp	byte [r14], 0x5E
	je	aml_ns_parent_loop

aml_ns_segpath:
	cmp	r14, r15
	jae	aml_ns_truncated

	movzx	eax, byte [r14]

	cmp	al, 0x00
	je	aml_ns_null

	cmp	al, 0x2E
	je	aml_ns_dual

	cmp	al, 0x2F
	je	aml_ns_multi

	call	aml_name_seg_emit
	jmp	aml_ns_finish

aml_ns_dual:
	inc	r14

	call	aml_name_seg_emit
	call	aml_ns_emit_lit_dot
	call	aml_name_seg_emit

	jmp	aml_ns_finish

aml_ns_multi:
	inc	r14

	call	aml_read_u8
	mov	r8d, eax

	test	r8d, r8d
	jz	aml_error_bad_name

aml_ns_multi_loop:
	call	aml_name_seg_emit

	dec	r8d
	jz	aml_ns_finish

	call	aml_ns_emit_lit_dot

	jmp	aml_ns_multi_loop

aml_ns_null:
	inc	r14
	jmp	aml_ns_finish

aml_ns_truncated:
	jmp	aml_error_truncated

aml_ns_finish:
	mov	word [rdi], 0

	lea	rdx, [aml_name_buf]
	call	print_str

	pop	r11
	pop	rdi
	ret

aml_ns_emit_lit_bs:
	cmp	rdi, r11
	jae	aml_ns_lit_skip
	mov	word [rdi], '\'
	add	rdi, 2
aml_ns_lit_skip:
	ret

aml_ns_emit_lit_caret:
	cmp	rdi, r11
	jae	aml_ns_lit_skip2
	mov	word [rdi], '^'
	add	rdi, 2
aml_ns_lit_skip2:
	ret

aml_ns_emit_lit_dot:
	cmp	rdi, r11
	jae	aml_ns_lit_skip3
	mov	word [rdi], '.'
	add	rdi, 2
aml_ns_lit_skip3:
	ret

aml_name_seg_emit:
	mov	rcx, 4
	call	aml_require

	; ---- NEW: copie brute du segment dans aml_path_segs ----
	push	rsi
	mov	eax, [aml_path_count]
	cmp	eax, AML_PATH_MAX_SEGS
	jae	aml_error_bad_name
	mov	edx, [r14]
	lea	rsi, [aml_path_segs]
	mov	[rsi + rax*4], edx
	inc	eax
	mov	[aml_path_count], eax
	pop	rsi
	; ---- fin NEW ----

	mov	ecx, 4

aml_nse_loop:
	movzx	eax, byte [r14]

	cmp	al, '_'
	je	aml_nse_char_ok

	cmp	al, 'A'
	jb	aml_nse_check_digit

	cmp	al, 'Z'
	jbe	aml_nse_char_ok

aml_nse_check_digit:
	cmp	ecx, 4
	je	aml_error_bad_name

	cmp	al, '0'
	jb	aml_error_bad_name

	cmp	al, '9'
	ja	aml_error_bad_name

aml_nse_char_ok:
	cmp	rdi, r11
	jae	aml_nse_skip

	mov	word [rdi], ax
	add	rdi, 2

aml_nse_skip:
	inc	r14
	dec	ecx
	jnz	aml_nse_loop

	ret
