
enter_ui:
	mov	rsp, [saved_rsp]

	; ---- NEW : erreur pendant le parse => rapport + arbre PARTIEL ----
	cmp	byte [aml_dump_done], 0
	jne	enter_ui_view
	cmp	dword [aml_node_count], 0
	je	enter_ui_view
	call	aml_print_stop_line
	call	aml_namespace_dump
	call	aml_print_stop_line
enter_ui_view:
	; se placer sur la fin du log
	mov	eax, [log_line_total]
	cmp	eax, [visible_rows_actual]
	jbe	enter_ui_top
	sub	eax, [visible_rows_actual]
	mov	[scroll_offset], eax
	jmp	enter_ui_draw
enter_ui_top:
	mov	dword [scroll_offset], 0
enter_ui_draw:
	; ---- fin NEW ----
	mov	byte [ui_mode], 1
	call	redraw_screen

input_loop:
	mov	qword [key_buf], 0

	mov	rcx, [r12 + 48]
	lea	rdx, [key_buf]
	mov	rax, [rcx + 8]
	call	rax

	mov	[dbg_status], rax

	cmp	rax, 0
	jne	input_loop

	movzx	ecx, word [key_buf]
	mov	[dbg_scancode], cx

	movzx	eax, word [key_buf + 2]
	mov	[dbg_unicode], ax

	cmp	eax, 0x77
	je	scroll_up

	cmp	eax, 0x57
	je	scroll_up

	cmp	eax, 0x73
	je	scroll_down

	cmp	eax, 0x53
	je	scroll_down

	cmp	cx, 0x09                      ; NEW : PageUp
	je	scroll_pgup
	cmp	cx, 0x0A                      ; NEW : PageDown
	je	scroll_pgdn
	cmp	cx, 0x05                      ; NEW : Home
	je	scroll_home
	cmp	cx, 0x06                      ; NEW : End
	je	scroll_end

	call	redraw_screen
	jmp	input_loop

scroll_up:
	cmp	dword [scroll_offset], 0
	je	scroll_up_redraw

	dec	dword [scroll_offset]

scroll_up_redraw:
	call	redraw_screen
	jmp	input_loop

scroll_down:
	mov	eax, [log_line_total]
	cmp	eax, [visible_rows_actual]
	jbe	scroll_down_redraw

	sub	eax, [visible_rows_actual]

	cmp	[scroll_offset], eax
	jge	scroll_down_redraw

	inc	dword [scroll_offset]

scroll_down_redraw:
	call	redraw_screen
	jmp	input_loop

scroll_pgup:
	mov	eax, [scroll_offset]
	sub	eax, [visible_rows_actual]
	jae	scroll_pgup_set
	xor	eax, eax
scroll_pgup_set:
	mov	[scroll_offset], eax
	call	redraw_screen
	jmp	input_loop

scroll_pgdn:
	mov	eax, [scroll_offset]
	add	eax, [visible_rows_actual]
	mov	edx, [log_line_total]
	sub	edx, [visible_rows_actual]
	jae	scroll_pgdn_max
	xor	edx, edx
scroll_pgdn_max:
	cmp	eax, edx
	jbe	scroll_pgdn_set
	mov	eax, edx
scroll_pgdn_set:
	mov	[scroll_offset], eax
	call	redraw_screen
	jmp	input_loop

scroll_home:
	mov	dword [scroll_offset], 0
	call	redraw_screen
	jmp	input_loop

scroll_end:
	mov	eax, [log_line_total]
	sub	eax, [visible_rows_actual]
	jae	scroll_end_set
	xor	eax, eax
scroll_end_set:
	mov	[scroll_offset], eax
	call	redraw_screen
	jmp	input_loop
