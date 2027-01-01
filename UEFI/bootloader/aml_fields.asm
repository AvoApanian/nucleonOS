
aml_do_opregion:
	lea	rdx, [aml_msg_opregion]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_OPREGION        ; NEW
	call	aml_ns_define                 ; NEW
	mov	[aml_tmp_idx], eax            ; NEW

	call	aml_read_u8
	call	aml_ns_tmp_set8               ; NEW : space

	push	rax
	lea	rdx, [aml_msg_space]
	call	print_str
	pop	rdx

	mov	ecx, 2
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject
	call	aml_ns_tmp_seta               ; NEW : offset

	push	rax
	lea	rdx, [aml_msg_offset]
	call	print_str
	pop	rdx

	mov	ecx, 16
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject
	call	aml_ns_tmp_setb               ; NEW : length

	push	rax
	lea	rdx, [aml_msg_length]
	call	print_str
	pop	rdx

	mov	ecx, 16
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	mov	ecx, [aml_tmp_idx]            ; NEW
	call	aml_ns_debug_node             ; NEW

	ret

aml_do_field:
	call	aml_enter_package

	lea	rdx, [aml_msg_field]
	call	print_str

	call	aml_name_string_read
	call	aml_ti_resolve_name
	mov	[aml_field_region], eax

	lea	rdx, [newline]
	call	print_str

	call	aml_read_u8
	mov	[aml_field_flags], al                        ; NEW
	mov	byte [aml_field_unit_type], AML_NODE_FIELD   ; NEW

	push	rax
	lea	rdx, [aml_msg_flags]
	call	print_str
	pop	rdx

	mov	ecx, 2
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	call	aml_field_list_parse

	call	aml_leave_package
	ret

aml_do_indexfield:
	call	aml_enter_package
	mov	dword [aml_field_region], AML_NODE_NONE

	lea	rdx, [aml_msg_indexfield]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	call	aml_read_u8
	mov	[aml_field_flags], al                             ; NEW
	mov	byte [aml_field_unit_type], AML_NODE_INDEXFIELD   ; NEW

	push	rax
	lea	rdx, [aml_msg_flags]
	call	print_str
	pop	rdx

	mov	ecx, 2
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	call	aml_field_list_parse

	call	aml_leave_package
	ret

aml_do_bankfield:
	call	aml_enter_package
	mov	dword [aml_field_region], AML_NODE_NONE

	lea	rdx, [aml_msg_bankfield]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject

	call	aml_read_u8
	mov	[aml_field_flags], al                            ; NEW
	mov	byte [aml_field_unit_type], AML_NODE_BANKFIELD   ; NEW

	push	rax
	lea	rdx, [aml_msg_flags]
	call	print_str
	pop	rdx

	mov	ecx, 2
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	call	aml_field_list_parse

	call	aml_leave_package
	ret

aml_field_list_parse:
	mov	dword [aml_field_bit_offset], 0

aml_field_loop:
	cmp	r14, r15
	jae	aml_field_done

	movzx	eax, byte [r14]

	cmp	al, 0x00
	je	aml_field_reserved

	cmp	al, 0x01
	je	aml_field_access

	cmp	al, 0x03
	je	aml_field_extaccess

	cmp	al, 0x02
	je	aml_field_connect

	jmp	aml_field_named

aml_field_reserved:
	inc	r14

	call	aml_read_pkg_length
	mov	[aml_field_width], eax

	lea	rdx, [aml_msg_reserved]
	call	print_str

	mov	edx, [aml_field_width]
	mov	ecx, 8
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	mov	eax, [aml_field_width]
	add	[aml_field_bit_offset], eax
	jc	aml_error_bad_package

	jmp	aml_field_loop

aml_field_access:
	mov	rcx, 3
	call	aml_require
	add	r14, 3

	lea	rdx, [aml_msg_access]
	call	print_str

	jmp	aml_field_loop

aml_field_extaccess:
	mov	rcx, 4
	call	aml_require
	add	r14, 4

	lea	rdx, [aml_msg_access]
	call	print_str

	jmp	aml_field_loop

aml_field_connect:
	inc	r14

	cmp	r14, r15
	jae	aml_field_connect_truncated

	movzx	eax, byte [r14]

	cmp	al, 0x11
	je	aml_field_connect_buffer

	lea	rdx, [aml_msg_connect_name]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	jmp	aml_field_loop

aml_field_connect_buffer:
	lea	rdx, [aml_msg_connect_buffer]
	call	print_str

	inc	r14
	call	aml_skip_pkg_object

	lea	rdx, [newline]
	call	print_str

	jmp	aml_field_loop

aml_field_connect_truncated:
	lea	rdx, [aml_msg_connect_unsupported]
	call	print_str

	mov	r14, r15
	jmp	aml_field_done

aml_field_named:
	lea	rdi, [aml_name_buf]
	lea	r11, [aml_name_buf]
	add	r11, (NAME_BUF_WORDS - 1) * 2

	mov	dword [aml_path_count], 0     ; NEW : reset du chemin structure
	mov	dword [aml_path_up], 0        ; NEW
	mov	byte [aml_path_root], 0       ; NEW

	call	aml_name_seg_emit

	mov	word [rdi], 0

	lea	rdx, [aml_name_buf]
	call	print_str

	lea	rdx, [aml_msg_bitoffset]
	call	print_str

	mov	edx, [aml_field_bit_offset]
	mov	ecx, 8
	call	print_hex

	call	aml_read_pkg_length
	mov	[aml_field_width], eax

	lea	rdx, [aml_msg_width]
	call	print_str

	mov	edx, [aml_field_width]
	mov	ecx, 8
	call	print_hex

	lea	rdx, [newline]
	call	print_str

	; ---- NEW : un node par field unit ----
	movzx	ecx, byte [aml_field_unit_type]
	call	aml_ns_define
	mov	[aml_tmp_idx], eax
	call	aml_ns_field_unit_fill
%if AML_LOG_FIELD_NODES
	mov	ecx, [aml_tmp_idx]
	call	aml_ns_debug_node
%endif
	; ---- fin NEW ----

	mov	eax, [aml_field_width]
	add	[aml_field_bit_offset], eax
	jc	aml_error_bad_package

	jmp	aml_field_loop

aml_field_done:
	ret
