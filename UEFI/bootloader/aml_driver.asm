AML_REC_MAX equ 80
AML_ERR_MAX equ 4096

aml_dump:
	mov	dword [aml_rec_depth], 0
	mov	dword [aml_err_count], 0
	mov	dword [aml_cur_table], 0
	mov	dword [aml_ssdt_ok], 0
	mov	dword [aml_ssdt_bad], 0

	lea	rdx, [amlParseStart]
	call	print_str

	call	aml_namespace_init

	call	aml_check_redraw

	lea	rdx, [aml_msg_tbl_dsdt]
	call	print_str
	call	aml_parse_table

	mov	rdx, r14
	sub	rdx, [aml_table_start]
	mov	[aml_dsdt_end], rdx
	mov	rdx, [aml_table_end]
	sub	rdx, [aml_table_start]
	mov	[aml_dsdt_size], rdx

	call	aml_load_ssdts

	lea	rdx, [amlParseDone]
	call	print_str

	lea	rdx, [aml_msg_fin_end]
	call	print_str
	mov	rdx, [aml_dsdt_end]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [aml_msg_fin_size]
	call	print_str
	mov	rdx, [aml_dsdt_size]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [aml_msg_fin_ssdt]
	call	print_str
	mov	edx, [aml_ssdt_ok]
	mov	ecx, 4
	call	print_hex
	lea	rdx, [aml_msg_fin_ssdtbad]
	call	print_str
	mov	edx, [aml_ssdt_bad]
	mov	ecx, 4
	call	print_hex
	lea	rdx, [aml_msg_fin_nodes]
	call	print_str
	mov	edx, [aml_node_count]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [aml_msg_fin_errs]
	call	print_str
	mov	edx, [aml_err_count]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [newline]
	call	print_str

	cmp	dword [aml_err_count], 0
	je	aml_dump_noerrs
	lea	rdx, [aml_msg_err_summary]
	call	print_str
	mov	edx, [aml_err_count]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [aml_msg_err_first]
	call	print_str
	mov	rdx, [aml_first_err_off]
	sub	rdx, [aml_first_err_base]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [aml_msg_tbl]
	call	print_str
	mov	edx, [aml_first_err_tbl]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [aml_msg_err_kind]
	call	print_str
	movzx	edx, byte [aml_first_err_kind]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [newline]
	call	print_str
aml_dump_noerrs:

	call	aml_check_redraw_force

	call	aml_namespace_dump

	call	aml_check_redraw

	ret

; entree : rbx = debut AML, r15 = longueur. Ne reinitialise PAS le namespace.
aml_parse_table:
	mov	r14, rbx
	mov	rax, r15
	add	rax, rbx
	jc	aml_error_truncated
	mov	r15, rax

	mov	[aml_table_start], r14
	mov	[aml_table_end], r15
	mov	dword [aml_pkg_depth], 0
	mov	dword [aml_ti_depth], 0
	mov	dword [aml_ti_call_depth], 0
	mov	byte [aml_error], 0
	mov	dword [aml_rec_depth], 0

	call	aml_term_list_parse

	cmp	dword [aml_scope_depth], 0
	jne	aml_error_desync
	cmp	dword [aml_current_node], 0
	jne	aml_error_desync
	ret

; charge chaque SSDT de la XSDT dans le meme namespace que la DSDT
aml_load_ssdts:
	mov	rsi, [acpi_xsdt_ptr]
	test	rsi, rsi
	jz	aml_ls_done
	mov	ecx, [rsi + 4]
	sub	ecx, 36
	jbe	aml_ls_done
	shr	ecx, 3
	lea	rdi, [rsi + 36]
aml_ls_loop:
	test	ecx, ecx
	jz	aml_ls_done
	mov	[aml_xs_cnt], ecx
	mov	[aml_xs_ptr], rdi
	mov	rax, [rdi]
	test	rax, rax
	jz	aml_ls_next
	cmp	dword [rax], 0x54445353
	jne	aml_ls_next
	mov	edx, [rax + 4]
	cmp	edx, 36
	jbe	aml_ls_bad
	cmp	edx, 0x00800000
	ja	aml_ls_bad
	mov	r8, rax
	mov	r9d, edx
	xor	ecx, ecx
aml_ls_sum:
	add	cl, [r8]
	inc	r8
	dec	r9d
	jnz	aml_ls_sum
	test	cl, cl
	jnz	aml_ls_bad
	mov	[aml_ssdt_ptr], rax
	mov	[aml_ssdt_len], edx
	inc	dword [aml_cur_table]
	inc	dword [aml_ssdt_ok]
	lea	rdx, [aml_msg_tbl_ssdt]
	call	print_str
	mov	edx, [aml_cur_table]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [aml_msg_tbl_size]
	call	print_str
	mov	edx, [aml_ssdt_len]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [newline]
	call	print_str
	mov	rbx, [aml_ssdt_ptr]
	add	rbx, 36
	mov	r15d, [aml_ssdt_len]
	sub	r15d, 36
	call	aml_parse_table
	jmp	aml_ls_next
aml_ls_bad:
	inc	dword [aml_ssdt_bad]
aml_ls_next:
	mov	rdi, [aml_xs_ptr]
	add	rdi, 8
	mov	ecx, [aml_xs_cnt]
	dec	ecx
	jmp	aml_ls_loop
aml_ls_done:
	ret
