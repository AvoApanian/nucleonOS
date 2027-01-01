
aml_check_redraw_force:                ; NEW : redessine a coup sur
	mov	dword [aml_redraw_tick], AML_REDRAW_MASK
	jmp	aml_check_redraw

aml_check_redraw:
	cmp	byte [redraw_pending], 0
	je	aml_check_redraw_done

	; ---- NEW : pendant le parse, ne redessine que 1 appel sur 1024 ----
	cmp	byte [ui_mode], 0
	jne	aml_check_redraw_run
	inc	dword [aml_redraw_tick]
	test	dword [aml_redraw_tick], AML_REDRAW_MASK
	jnz	aml_check_redraw_done
	; ---- fin NEW ----

aml_check_redraw_run:
	mov	byte [redraw_pending], 0

	cmp	byte [ui_mode], 0
	jne	aml_check_redraw_go

	mov	eax, [log_line_total]
	cmp	eax, [visible_rows_actual]
	jbe	aml_check_redraw_noclamp

	sub	eax, [visible_rows_actual]
	mov	[scroll_offset], eax
	jmp	aml_check_redraw_go

aml_check_redraw_noclamp:
	mov	dword [scroll_offset], 0

aml_check_redraw_go:
	call	redraw_screen

aml_check_redraw_done:
	ret

aml_require:
	mov	rax, r14
	add	rax, rcx
	jc	aml_error_truncated

	cmp	rax, r15
	ja	aml_error_truncated

	cmp	rax, [aml_table_end]
	ja	aml_error_truncated

	cmp	r14, [aml_table_start]
	jb	aml_error_truncated

	cmp	r15, [aml_table_end]
	ja	aml_error_desync

	ret

aml_read_u8:
	push	rcx
	mov	rcx, 1
	call	aml_require
	pop	rcx
	movzx	eax, byte [r14]
	inc	r14
	ret

aml_read_u16:
	push	rcx
	mov	rcx, 2
	call	aml_require
	pop	rcx
	movzx	eax, word [r14]
	add	r14, 2
	ret

aml_read_u32:
	push	rcx
	mov	rcx, 4
	call	aml_require
	pop	rcx
	mov	eax, [r14]
	add	r14, 4
	ret

aml_read_u64:
	push	rcx
	mov	rcx, 8
	call	aml_require
	pop	rcx
	mov	rax, [r14]
	add	r14, 8
	ret

aml_read_pkg_length:
	call	aml_read_u8
	mov	r10d, eax
	mov	r11d, r10d
	shr	r11d, 6
	and	r10d, 0x3F

	test	r11d, r11d
	jnz	aml_pkg_multi

	mov	eax, r10d
	ret

aml_pkg_multi:
	test	r10d, 0x30
	jnz	aml_error_bad_package

	and	r10d, 0x0F
	mov	r9d, r10d
	mov	r8d, 4

aml_pkg_byteloop:
	call	aml_read_u8
	mov	ecx, r8d
	shl	eax, cl
	or	r9d, eax
	add	r8d, 8
	dec	r11d
	jnz	aml_pkg_byteloop

	mov	eax, r9d
	ret

aml_enter_package:
	push	r14
	call	aml_read_pkg_length
	pop	rcx

	add	rax, rcx
	jc	aml_error_bad_package

	cmp	rax, r14
	jb	aml_error_bad_package

	cmp	rax, r15
	ja	aml_error_bad_package

	cmp	rax, [aml_table_end]
	ja	aml_error_bad_package

	mov	edx, [aml_pkg_depth]
	cmp	edx, AML_PKG_MAX
	jae	aml_error_depth

	lea	r10, [aml_pkg_stack]
	mov	[r10 + rdx * 8], r15
	inc	edx
	mov	[aml_pkg_depth], edx

	mov	r15, rax
	ret

aml_leave_package:
	cmp	r14, r15
	jne	aml_error_desync

	mov	edx, [aml_pkg_depth]
	test	edx, edx
	jz	aml_error_desync

	dec	edx
	mov	[aml_pkg_depth], edx

	lea	r10, [aml_pkg_stack]
	mov	r15, [r10 + rdx * 8]

	cmp	r14, r15
	ja	aml_error_desync

	ret

aml_skip_pkg_object:
	call	aml_enter_package

	lea	rdx, [aml_msg_end_eq]
	call	print_str

	mov	rdx, r15
	mov	ecx, 16
	call	print_hex

	mov	r14, r15

	call	aml_leave_package
	ret
