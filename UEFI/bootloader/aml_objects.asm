
aml_do_scope:
	call	aml_enter_package

	lea	rdx, [aml_msg_scope]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	; ---- NEW ----
	mov	ecx, [aml_path_count]
	call	aml_ns_walk                   ; Scope = find-or-create de tous les segments
	mov	ecx, eax
	lea	rdx, [aml_lbl_scope]
	call	aml_ns_debug_node_label       ; preserve rcx
	call	aml_scope_enter_node          ; push current; current = node
	; ---- fin NEW ----

	call	aml_term_list_parse

	call	aml_scope_pop                 ; NEW
	call	aml_leave_package
	ret

aml_do_device:
	call	aml_enter_package

	lea	rdx, [aml_msg_device]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_DEVICE          ; NEW
	call	aml_ns_define_log             ; NEW : ecx = nouvel index
	call	aml_scope_enter_node          ; NEW

	call	aml_term_list_parse

	call	aml_scope_pop                 ; NEW
	call	aml_leave_package
	ret

aml_do_processor:
	call	aml_enter_package

	lea	rdx, [aml_msg_processor]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_PROCESSOR       ; NEW
	call	aml_ns_define_log             ; NEW
	call	aml_scope_enter_node          ; NEW

	call	aml_read_u8
	call	aml_read_u32
	call	aml_read_u8

	call	aml_term_list_parse

	call	aml_scope_pop                 ; NEW
	call	aml_leave_package
	ret

aml_do_powerresource:
	call	aml_enter_package

	lea	rdx, [aml_msg_powerres]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_POWERRESOURCE   ; NEW
	call	aml_ns_define_log             ; NEW
	call	aml_scope_enter_node          ; NEW

	call	aml_read_u8
	call	aml_read_u16

	call	aml_term_list_parse

	call	aml_scope_pop                 ; NEW
	call	aml_leave_package
	ret

aml_do_thermalzone:
	call	aml_enter_package

	lea	rdx, [aml_msg_thermal]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_THERMALZONE     ; NEW
	call	aml_ns_define_log             ; NEW
	call	aml_scope_enter_node          ; NEW

	call	aml_term_list_parse

	call	aml_scope_pop                 ; NEW
	call	aml_leave_package
	ret

aml_do_alias:
	lea	rdx, [aml_msg_alias]
	call	print_str

	call	aml_name_string_read
	call	aml_ti_resolve_name
	mov	[aml_alias_src], eax

	lea	rdx, [newline]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_ALIAS
	call	aml_ns_define_log
	call	aml_ns_node_addr
	mov	edx, [aml_alias_src]
	mov	[rax + AN_VALUE], rdx

	ret

aml_do_external:
	lea	rdx, [aml_msg_external]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

%if AML_EXTERNAL_CREATES_NODE
	mov	ecx, AML_NODE_EXTERNAL
	call	aml_ns_define_log
	mov	[aml_tmp_idx], eax
%endif

	call	aml_read_u8
%if AML_EXTERNAL_CREATES_NODE
	call	aml_ns_tmp_set8               ; type d'objet
%endif
	call	aml_read_u8

	ret

aml_do_mutex:
	lea	rdx, [aml_msg_mutex]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_MUTEX           ; NEW
	call	aml_ns_define_log             ; NEW
	mov	[aml_tmp_idx], eax            ; NEW

	call	aml_read_u8
	call	aml_ns_tmp_set8               ; NEW : sync flags

	ret

aml_do_event:
	lea	rdx, [aml_msg_event]
	call	print_str

	call	aml_name_string_read

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_EVENT           ; NEW
	call	aml_ns_define_log             ; NEW

	ret

aml_do_name:
	lea	rdx, [aml_msg_name]
	call	print_str

	call	aml_name_string_read

	mov	ecx, AML_NODE_NAME            ; NEW : cree AVANT que la valeur ne reutilise le buffer
	call	aml_ns_define                 ; NEW
	mov	[aml_tmp_idx], eax            ; NEW

	call	aml_parse_data_ref_object

	; ---- NEW ----
	mov	eax, [aml_tmp_idx]
	call	aml_ns_node_addr
	movzx	edx, byte [aml_last_vkind]
	mov	[rax + AN_VKIND], dl
	mov	rdx, [aml_last_value]
	mov	[rax + AN_VALUE], rdx
	cmp	byte [aml_last_vkind], AML_VK_BUFFER
	jne	aml_dn_nobuf
	mov	rdx, [aml_last_pkgstart]
	mov	[rax + AN_AUX_A], rdx
	mov	rdx, [aml_last_pkgend]
	mov	[rax + AN_AUX_B], rdx
aml_dn_nobuf:
	; ---- fin NEW ----

	lea	rdx, [newline]
	call	print_str

	mov	ecx, [aml_tmp_idx]            ; NEW
	call	aml_ns_debug_node             ; NEW

	ret

aml_parse_data_ref_object:
	mov	byte [aml_error], 0
	mov	byte [aml_last_vkind], AML_VK_NONE     ; NEW
	mov	qword [aml_last_value], 0              ; NEW

	cmp	r14, r15
	jae	aml_dro_truncated

	movzx	eax, byte [r14]

	cmp	al, 0x0D
	je	aml_dro_string

	cmp	al, 0x11
	je	aml_dro_skip_pkg

	cmp	al, 0x12
	je	aml_dro_skip_pkg

	cmp	al, 0x13
	je	aml_dro_skip_pkg

	call	aml_read_termarg_integer

	cmp	byte [aml_error], 0
	jne	aml_unsupported_dataobject

	mov	[aml_last_value], rax                  ; NEW
	mov	byte [aml_last_vkind], AML_VK_INT      ; NEW

	push	rax
	lea	rdx, [aml_msg_eq_hex]
	call	print_str
	pop	rdx

	mov	ecx, 16
	call	print_hex
	ret

aml_dro_truncated:
	jmp	aml_error_truncated

aml_dro_skip_pkg:
	inc	r14
	mov	[aml_last_pkgstart], r14

	mov	dl, AML_VK_BUFFER                      ; NEW (al = opcode, inchange)
	cmp	al, 0x12
	jne	aml_dro_k1
	mov	dl, AML_VK_PACKAGE
aml_dro_k1:
	cmp	al, 0x13
	jne	aml_dro_k2
	mov	dl, AML_VK_VARPACKAGE
aml_dro_k2:
	mov	[aml_last_vkind], dl                   ; NEW

	lea	rdx, [aml_msg_eq_data]
	call	print_str

	call	aml_skip_pkg_object
	mov	[aml_last_pkgend], r14
	ret

aml_dro_string:
	inc	r14
	mov	byte [aml_last_vkind], AML_VK_STRING   ; NEW

	lea	rdi, [aml_name_buf]
	lea	r11, [aml_name_buf]
	add	r11, (NAME_BUF_WORDS - 1) * 2

aml_dro_str_loop:
	cmp	r14, r15
	jae	aml_error_truncated

	movzx	eax, byte [r14]

	cmp	al, 0x00
	je	aml_dro_str_terminated

	cmp	rdi, r11
	jae	aml_dro_str_skipchar

	mov	word [rdi], ax
	add	rdi, 2

aml_dro_str_skipchar:
	inc	r14
	jmp	aml_dro_str_loop

aml_dro_str_terminated:
	inc	r14

aml_dro_str_done:
	mov	word [rdi], 0

	lea	rdx, [aml_msg_eq_str]
	call	print_str

	lea	rdx, [aml_name_buf]
	call	print_str

	ret

aml_do_bufferstmt:
	call	aml_enter_package

	lea	rdx, [aml_msg_bufferstmt]
	call	print_str

	mov	byte [aml_error], 0
	cmp	r14, r15
	jae	aml_buffer_no_size

	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_buffer_no_size

	push	rax
	lea	rdx, [aml_msg_buffersize]
	call	print_str
	pop	rdx
	mov	ecx, 16
	call	print_hex
	jmp	aml_buffer_body

aml_buffer_no_size:
	mov	byte [aml_error], 0
	lea	rdx, [aml_msg_eq_data]
	call	print_str

aml_buffer_body:
	mov	r14, r15

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_BUFFER          ; NEW
	call	aml_ns_define_anon_log        ; NEW

	call	aml_leave_package
	ret

aml_do_packagestmt:
	call	aml_enter_package

	lea	rdx, [aml_msg_packagestmt]
	call	print_str

	cmp	r14, r15
	jae	aml_package_no_count

	call	aml_read_u8
	push	rax
	lea	rdx, [aml_msg_numelements]
	call	print_str
	pop	rdx
	mov	ecx, 2
	call	print_hex
	jmp	aml_package_body

aml_package_no_count:
	lea	rdx, [aml_msg_eq_data]
	call	print_str

aml_package_body:
	mov	r14, r15

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_PACKAGE         ; NEW
	call	aml_ns_define_anon_log        ; NEW

	call	aml_leave_package
	ret

aml_do_varpackagestmt:
	call	aml_enter_package

	lea	rdx, [aml_msg_varpackagestmt]
	call	print_str

	mov	byte [aml_error], 0
	cmp	r14, r15
	jae	aml_varpackage_no_count

	call	aml_read_termarg_integer
	cmp	byte [aml_error], 0
	jne	aml_varpackage_no_count

	push	rax
	lea	rdx, [aml_msg_numelements]
	call	print_str
	pop	rdx
	mov	ecx, 16
	call	print_hex
	jmp	aml_varpackage_body

aml_varpackage_no_count:
	mov	byte [aml_error], 0
	lea	rdx, [aml_msg_eq_data]
	call	print_str

aml_varpackage_body:
	mov	r14, r15

	lea	rdx, [newline]
	call	print_str

	mov	ecx, AML_NODE_VARPACKAGE      ; NEW
	call	aml_ns_define_anon_log        ; NEW

	call	aml_leave_package
	ret
