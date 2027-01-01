
; ---------------- setters sur le node [aml_tmp_idx] -------------------
; (preservent rax et rdx)
aml_ns_tmp_set8:
	push	rax
	push	rdx
	mov	eax, [aml_tmp_idx]
	call	aml_ns_node_addr
	mov	rdx, [rsp + 8]
	mov	[rax + AN_AUX8], dl
	pop	rdx
	pop	rax
	ret

aml_ns_tmp_seta:
	push	rax
	push	rdx
	mov	eax, [aml_tmp_idx]
	call	aml_ns_node_addr
	mov	rdx, [rsp + 8]
	mov	[rax + AN_AUX_A], rdx
	pop	rdx
	pop	rax
	ret

aml_ns_tmp_setb:
	push	rax
	push	rdx
	mov	eax, [aml_tmp_idx]
	call	aml_ns_node_addr
	mov	rdx, [rsp + 8]
	mov	[rax + AN_AUX_B], rdx
	pop	rdx
	pop	rax
	ret

aml_ns_field_unit_fill:
	mov	eax, [aml_tmp_idx]
	call	aml_ns_node_addr
	mov	edx, [aml_field_bit_offset]
	mov	[rax + AN_AUX_A], rdx
	mov	edx, [aml_field_width]
	mov	[rax + AN_AUX_B], rdx
	movzx	edx, byte [aml_field_flags]
	mov	[rax + AN_AUX8], dl
	mov	edx, [aml_field_region]
	mov	[rax + AN_VALUE], rdx
	ret

; =====================================================================
;  DEBUG : "NODE: TYPE \chemin [= valeur]"
; =====================================================================

; eax = index -> aml_path_buf = "\_SB_.PCI0" (UTF-16). clobber: rcx, rdx, rsi, rdi, r8, r9
aml_ns_build_path:
	xor	ecx, ecx
aml_nsbp_collect:
	cmp	ecx, 128
	jae	aml_error_invalid_node
	lea	rdx, [aml_pathtmp]
	mov	[rdx + rcx*4], eax
	inc	ecx
	test	eax, eax
	jz	aml_nsbp_emit
	push	rcx
	call	aml_ns_node_addr
	pop	rcx
	mov	eax, [rax + AN_PARENT]
	jmp	aml_nsbp_collect

aml_nsbp_emit:
	lea	rdi, [aml_path_buf]
	mov	word [rdi], '\'
	add	rdi, 2
	dec	ecx                           ; saute root (dernier collecte)
	mov	r9d, 1                        ; "premier segment" => pas de '.'
aml_nsbp_node:
	test	ecx, ecx
	jz	aml_nsbp_done
	dec	ecx
	lea	rdx, [aml_pathtmp]
	mov	eax, [rdx + rcx*4]
	push	rcx
	call	aml_ns_node_addr
	pop	rcx
	mov	esi, [rax + AN_NAME]
	test	r9d, r9d
	jnz	aml_nsbp_nosep
	mov	word [rdi], '.'
	add	rdi, 2
aml_nsbp_nosep:
	xor	r9d, r9d
	test	esi, esi
	jnz	aml_nsbp_chars
	mov	word [rdi + 0], '<'
	mov	word [rdi + 2], 'a'
	mov	word [rdi + 4], 'n'
	mov	word [rdi + 6], 'o'
	mov	word [rdi + 8], 'n'
	mov	word [rdi + 10], '>'
	add	rdi, 12
	jmp	aml_nsbp_node
aml_nsbp_chars:
	mov	r8d, 4
aml_nsbp_ch:
	mov	eax, esi
	and	eax, 0xFF
	mov	[rdi], ax
	add	rdi, 2
	shr	esi, 8
	dec	r8d
	jnz	aml_nsbp_ch
	jmp	aml_nsbp_node
aml_nsbp_done:
	mov	word [rdi], 0
	ret

; rax = adresse node : affiche " = 0x..." pour NAME, " = <buffer>" etc.
aml_ns_print_value:
	movzx	edx, byte [rax + AN_VKIND]
	test	edx, edx
	jz	aml_npv_ret
	cmp	edx, AML_VK_INT
	je	aml_npv_int
	cmp	edx, AML_VK_VARPACKAGE
	ja	aml_npv_ret
	shl	edx, 5
	lea	rcx, [aml_vk_names]
	add	rdx, rcx
	call	print_str
aml_npv_ret:
	ret
aml_npv_int:
	push	rax
	lea	rdx, [aml_nd_eq]
	call	print_str
	pop	rax
	mov	rdx, [rax + AN_VALUE]
	mov	ecx, 8
	mov	rax, rdx
	shr	rax, 32
	jz	aml_npv_w
	mov	ecx, 16
aml_npv_w:
	call	print_hex
	ret

; ecx = index, rdx = label UTF-16. Preserve rcx.
aml_ns_debug_node_label:
	push	rcx
	push	rdx
	lea	rdx, [aml_nd_prefix]
	call	print_str
	pop	rdx
	call	print_str
	lea	rdx, [aml_nd_space]
	call	print_str
	mov	eax, [rsp]
	call	aml_ns_build_path
	lea	rdx, [aml_path_buf]
	call	print_str
	mov	eax, [rsp]
	call	aml_ns_node_addr
	cmp	byte [rax + AN_TYPE], AML_NODE_NAME
	jne	aml_ndl_nl
	call	aml_ns_print_value
aml_ndl_nl:
	lea	rdx, [newline]
	call	print_str
	pop	rcx
	ret

; ecx = index : le label est le nom du type du node. Preserve rcx.
aml_ns_debug_node:
	push	rcx
	mov	eax, ecx
	call	aml_ns_node_addr
	movzx	eax, byte [rax + AN_TYPE]
	cmp	eax, AML_NODE_TYPE_COUNT
	jae	aml_error_invalid_node
	shl	eax, 5
	lea	rdx, [aml_type_names]
	add	rdx, rax
	pop	rcx
	jmp	aml_ns_debug_node_label

; ligne de diagnostic : offset AML (dans le bloc AML) ou le parse s'est arrete
aml_print_stop_line:
	movzx	edx, byte [aml_error_kind]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [aml_nd_space]
	call	print_str
	lea	rdx, [aml_msg_stop_at]
	call	print_str
	mov	rdx, [aml_error_offset]
	sub	rdx, [aml_table_start]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [aml_msg_stop_nodes]
	call	print_str
	mov	edx, [aml_node_count]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [aml_msg_error_code]
	call	print_str
	movzx	edx, byte [aml_error_kind]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [aml_msg_tbl]
	call	print_str
	mov	edx, [aml_cur_table]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [newline]
	call	print_str

	; ---- octets autour de l'arret : 8 avant, '|' puis l'octet fautif et la suite ----
	lea	rdx, [aml_msg_stop_bytes]
	call	print_str
	mov	rsi, [aml_error_offset]
	sub	rsi, 8
	cmp	rsi, [aml_table_start]
	jae	aml_psl_start_ok
	mov	rsi, [aml_table_start]
aml_psl_start_ok:
	mov	r10d, 20
aml_psl_loop:
	cmp	rsi, [aml_table_end]
	jae	aml_psl_done
	cmp	rsi, [aml_error_offset]
	jne	aml_psl_nomark
	lea	rdx, [aml_msg_stop_mark]
	call	print_str
aml_psl_nomark:
	movzx	edx, byte [rsi]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [aml_nd_space]
	call	print_str
	inc	rsi
	dec	r10d
	jnz	aml_psl_loop
aml_psl_done:
	lea	rdx, [newline]
	call	print_str
	ret

; =====================================================================
;  DUMP de l'arbre (iteratif : pas de recursion, pas de pile CPU)
;  Parcours preordre via first_child / next_sibling / parent.
; =====================================================================
aml_namespace_dump:
	mov	byte [aml_dump_done], 1       ; NEW
	lea	rdx, [aml_msg_ns_hdr]
	call	print_str
	cmp	dword [aml_node_count], 0
	je	aml_error_invalid_node
	mov	dword [aml_dump_node], 0
	mov	dword [aml_dump_depth], 0
	mov	dword [aml_dump_steps], 0

aml_nsd_visit:
	mov	eax, [aml_dump_steps]
	inc	eax
	mov	[aml_dump_steps], eax
	cmp	eax, [aml_node_count]
	ja	aml_error_invalid_node        ; plus de visites que de nodes => cycle

	call	aml_ns_dump_line

	mov	eax, [aml_dump_node]
	call	aml_ns_node_addr
	mov	eax, [rax + AN_FIRST]
	cmp	eax, AML_NODE_NONE
	je	aml_nsd_up
	mov	[aml_dump_node], eax
	inc	dword [aml_dump_depth]
	jmp	aml_nsd_visit

aml_nsd_up:
	mov	eax, [aml_dump_node]
	test	eax, eax
	jz	aml_nsd_done                  ; on est remonte jusqu'a root
	call	aml_ns_node_addr
	mov	edx, [rax + AN_NEXT]
	cmp	edx, AML_NODE_NONE
	jne	aml_nsd_sibling
	mov	eax, [rax + AN_PARENT]
	mov	[aml_dump_node], eax
	dec	dword [aml_dump_depth]
	jmp	aml_nsd_up
aml_nsd_sibling:
	mov	[aml_dump_node], edx
	jmp	aml_nsd_visit
aml_nsd_done:
	ret

; affiche le node [aml_dump_node] avec indentation [aml_dump_depth]
aml_ns_dump_line:
	lea	rdi, [aml_path_buf]
	mov	ecx, [aml_dump_depth]
	cmp	ecx, 60
	jbe	aml_nsdl_indent
	mov	ecx, 60
aml_nsdl_indent:
	add	ecx, ecx
	jz	aml_nsdl_name
aml_nsdl_sp:
	mov	word [rdi], ' '
	add	rdi, 2
	dec	ecx
	jnz	aml_nsdl_sp
aml_nsdl_name:
	mov	eax, [aml_dump_node]
	call	aml_ns_node_addr
	mov	esi, [rax + AN_NAME]
	movzx	r9d, byte [rax + AN_TYPE]
	cmp	r9d, AML_NODE_TYPE_COUNT
	jae	aml_error_invalid_node
	test	esi, esi
	jnz	aml_nsdl_chars
	mov	word [rdi + 0], '<'
	mov	word [rdi + 2], 'a'
	mov	word [rdi + 4], 'n'
	mov	word [rdi + 6], 'o'
	mov	word [rdi + 8], 'n'
	mov	word [rdi + 10], '>'
	add	rdi, 12
	jmp	aml_nsdl_after
aml_nsdl_chars:
	mov	r8d, 4
aml_nsdl_ch:
	mov	eax, esi
	and	eax, 0xFF
	jz	aml_nsdl_after                ; root = "\" puis zeros
	mov	[rdi], ax
	add	rdi, 2
	shr	esi, 8
	dec	r8d
	jnz	aml_nsdl_ch
aml_nsdl_after:
	mov	word [rdi + 0], ' '
	mov	word [rdi + 2], '['
	add	rdi, 4
	shl	r9d, 5
	lea	rdx, [aml_type_names]
	add	rdx, r9
aml_nsdl_tn:
	movzx	eax, word [rdx]
	test	eax, eax
	jz	aml_nsdl_tn_done
	mov	[rdi], ax
	add	rdi, 2
	add	rdx, 2
	jmp	aml_nsdl_tn
aml_nsdl_tn_done:
	mov	word [rdi + 0], ']'
	mov	word [rdi + 2], 13
	mov	word [rdi + 4], 10
	mov	word [rdi + 6], 0
	lea	rdx, [aml_path_buf]
	call	print_str
	ret
