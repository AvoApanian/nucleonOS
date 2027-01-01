
redraw_screen:
	push	rbp
	mov	rbp, rsp
	sub	rsp, 32
	and	rsp, -16

	mov	rcx, r13
	mov	rax, [r13 + 48]
	call	rax

	mov	rcx, r13
	mov	rdx, 9
	mov	rax, [r13 + 40]
	call	rax

	call	draw_banner
	call	draw_debug_line

	mov	rcx, r13
	mov	rdx, 7
	mov	rax, [r13 + 40]
	call	rax

	mov	eax, [scroll_offset]
	mov	[redraw_line], eax
	mov	dword [redraw_row], 0

redraw_loop:
	mov	eax, [redraw_row]
	cmp	eax, [visible_rows_actual]
	jae	redraw_done

	mov	eax, [redraw_line]
	cmp	eax, [log_line_total]
	jae	redraw_done

	call	draw_log_line

	inc	dword [redraw_line]
	inc	dword [redraw_row]
	jmp	redraw_loop

redraw_done:
	mov	rsp, rbp
	pop	rbp
	ret

draw_banner:
	sub	rsp, 40

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine1]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine2]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine3]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine4]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine5]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine6]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine7]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine8]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine9]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [bannerLine10]
	call	rax

	add	rsp, 40
	ret

dbg_out:
	sub	rsp, 40
	mov	rcx, r13
	mov	rax, [r13 + 8]
	call	rax
	add	rsp, 40
	ret

draw_debug_line:
	sub	rsp, 40

	mov	rcx, r13
	xor	edx, edx
	mov	r8d, LOG_START_ROW - 1
	mov	rax, [r13 + 56]
	call	rax

	lea	rdx, [dbg_label_scan]
	call	dbg_out

	movzx	edx, word [dbg_scancode]
	lea	rdi, [debug_hex_scratch]
	mov	ecx, 4
	call	hex_to_utf16
	lea	rdx, [debug_hex_scratch]
	call	dbg_out

	lea	rdx, [dbg_label_uni]
	call	dbg_out

	movzx	edx, word [dbg_unicode]
	lea	rdi, [debug_hex_scratch]
	mov	ecx, 4
	call	hex_to_utf16
	lea	rdx, [debug_hex_scratch]
	call	dbg_out

	lea	rdx, [dbg_label_status]
	call	dbg_out

	mov	rdx, [dbg_status]
	lea	rdi, [debug_hex_scratch]
	mov	ecx, 16
	call	hex_to_utf16
	lea	rdx, [debug_hex_scratch]
	call	dbg_out

	lea	rdx, [dbg_label_off]
	call	dbg_out

	mov	edx, [scroll_offset]
	lea	rdi, [debug_hex_scratch]
	mov	ecx, 8
	call	hex_to_utf16
	lea	rdx, [debug_hex_scratch]
	call	dbg_out

	lea	rdx, [dbg_label_tot]
	call	dbg_out

	mov	edx, [log_line_total]
	lea	rdi, [debug_hex_scratch]
	mov	ecx, 8
	call	hex_to_utf16
	lea	rdx, [debug_hex_scratch]
	call	dbg_out

	lea	rdx, [dbg_label_vis]
	call	dbg_out

	mov	edx, [visible_rows_actual]
	lea	rdi, [debug_hex_scratch]
	mov	ecx, 8
	call	hex_to_utf16
	lea	rdx, [debug_hex_scratch]
	call	dbg_out

	add	rsp, 40
	ret

draw_log_line:
	mov	eax, [redraw_line]
	cmp	eax, [log_line_total]
	jae	draw_log_skip

	lea	rdx, [log_line_ptr]
	mov	rsi, [rdx + rax * 8]

	lea	rax, [log_buffer]
	cmp	rsi, rax
	jb	draw_log_skip

	lea	rax, [log_buffer]
	add	rax, LOG_BUF_WORDS * 2
	cmp	rsi, rax
	ja	draw_log_skip

	lea	rdi, [line_scratch]
	lea	r8, [line_scratch]
	add	r8, (LINE_SCRATCH_WORDS - 1) * 2

draw_log_copy:
	cmp	rdi, r8
	jae	draw_log_copy_done

	lea	r9, [log_buffer]
	add	r9, LOG_BUF_WORDS * 2
	cmp	rsi, r9
	jae	draw_log_copy_done

	movzx	ecx, word [rsi]

	cmp	cx, 13
	je	draw_log_copy_done

	cmp	cx, 10
	je	draw_log_copy_done

	test	cx, cx
	jz	draw_log_copy_done

	mov	word [rdi], cx
	add	rdi, 2
	add	rsi, 2
	jmp	draw_log_copy

draw_log_copy_done:
	mov	word [rdi], 0

	sub	rsp, 40

	mov	rcx, r13
	mov	edx, 0
	mov	r8d, [redraw_row]
	add	r8d, LOG_START_ROW
	mov	rax, [r13 + 56]
	call	rax

	mov	rcx, r13
	mov	rax, [r13 + 8]
	lea	rdx, [line_scratch]
	call	rax

	add	rsp, 40

draw_log_skip:
	ret


