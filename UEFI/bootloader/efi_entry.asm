efiMain:
	sub	rsp, 40
	mov	[saved_rsp], rsp
	mov	r12, rdx
	mov	r13, [r12 + 64]

	; ---- NEW : desactive le watchdog UEFI (reset auto apres ~5 min) ----
	; BootServices = SystemTable+96 ; SetWatchdogTimer = BootServices+256
	mov	rax, [r12 + 96]
	xor	ecx, ecx
	xor	edx, edx
	xor	r8d, r8d
	xor	r9d, r9d
	call	[rax + 256]
	; ---- fin NEW ----

	mov	dword [visible_rows_actual], VISIBLE_ROWS

	mov	rax, [r13 + 72]
	mov	eax, [rax + 4]
	cdqe
	mov	rdx, rax
	mov	rcx, r13
	lea	r8, [console_query_cols]
	lea	r9, [console_query_rows]
	mov	rax, [r13 + 24]
	call	rax

	test	rax, rax
	jnz	console_rows_done

	mov	eax, [console_query_rows]
	cmp	eax, LOG_START_ROW + 1
	jbe	console_rows_done

	sub	eax, LOG_START_ROW
	cmp	eax, VISIBLE_ROWS
	jbe	console_rows_use

	mov	eax, VISIBLE_ROWS

console_rows_use:
	mov	[visible_rows_actual], eax

console_rows_done:
	lea	rax, [log_buffer]
	mov	[log_write_ptr], rax
	mov	[log_line_ptr], rax
	mov	dword [log_line_total], 1
	mov	dword [scroll_offset], 0
	mov	byte [log_full], 0
	mov	byte [redraw_pending], 0
	mov	byte [ui_mode], 0

	call	redraw_screen

	lea	rdx, [message]
	call	print_str

	mov	rcx, [r12 + 104]
	mov	rbx, [r12 + 112]
