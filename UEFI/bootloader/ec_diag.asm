

ec_diag:
	PS	ec_msg_diag
	lea	rdi, [ec_hist]
	xor	eax, eax
	mov	ecx, 9
ec_dg_clr:
	mov	[rdi], eax
	add	rdi, 4
	dec	ecx
	jnz	ec_dg_clr
	mov	dword [ec_cnt], 0
	mov	dword [ec_hid_all], 0
	mov	dword [ec_i], 0
ec_dg_scan:
	mov	eax, [ec_i]
	cmp	eax, [aml_node_count]
	jae	ec_dg_hist
	call	aml_ns_node_addr
	movzx	edx, byte [rax + AN_TYPE]
	cmp	edx, AML_NODE_OPREGION
	jne	ec_dg_notreg
	movzx	edx, byte [rax + AN_AUX8]
	cmp	edx, 8
	jbe	ec_dg_binreg
	mov	edx, 8
ec_dg_binreg:
	lea	rcx, [ec_hist]
	inc	dword [rcx + rdx*4]
	jmp	ec_dg_next
ec_dg_notreg:
	cmp	edx, AML_NODE_NAME
	jne	ec_dg_dev
	mov	edx, [rax + AN_NAME]
	cmp	edx, '_HID'
	je	ec_dg_hid
	cmp	edx, '_CID'
	jne	ec_dg_next
ec_dg_hid:
	inc	dword [ec_hid_all]
	jmp	ec_dg_next
ec_dg_dev:
	cmp	edx, AML_NODE_DEVICE
	jne	ec_dg_next
	mov	edx, [rax + AN_NAME]
	cmp	edx, 'H_EC'
	je	ec_dg_cand
	cmp	edx, 'EC0_'
	je	ec_dg_cand
	cmp	edx, 'EC__'
	je	ec_dg_cand
	cmp	edx, 'ECDV'
	jne	ec_dg_next
ec_dg_cand:
	inc	dword [ec_cnt]
	PS	ec_msg_cand
	mov	eax, [ec_i]
	call	aml_ns_build_path
	PS	aml_path_buf
	PS	newline
	mov	eax, [ec_i]
	call	aml_ns_node_addr
	mov	eax, [rax + AN_FIRST]
	mov	[ec_j], eax
ec_dg_child:
	mov	eax, [ec_j]
	cmp	eax, AML_NODE_NONE
	je	ec_dg_next
	PS	ec_msg_child
	mov	eax, [ec_j]
	call	aml_ns_build_path
	PS	aml_path_buf
	PS	ec_msg_type
	mov	eax, [ec_j]
	call	aml_ns_node_addr
	movzx	edx, byte [rax + AN_TYPE]
	mov	ecx, 2
	call	print_hex
	mov	eax, [ec_j]
	call	aml_ns_node_addr
	cmp	byte [rax + AN_VKIND], AML_VK_INT
	jne	ec_dg_nv
	PS	ec_msg_eq
	mov	eax, [ec_j]
	call	aml_ns_node_addr
	mov	edx, [rax + AN_VALUE]
	mov	ecx, 8
	call	print_hex
ec_dg_nv:
	PS	newline
	mov	eax, [ec_j]
	call	aml_ns_node_addr
	mov	eax, [rax + AN_NEXT]
	mov	[ec_j], eax
	jmp	ec_dg_child
ec_dg_next:
	inc	dword [ec_i]
	jmp	ec_dg_scan
ec_dg_hist:
	PS	ec_msg_hist
	xor	eax, eax
	mov	[ec_k], eax
ec_dg_hl:
	mov	eax, [ec_k]
	cmp	eax, 9
	jae	ec_dg_hend
	mov	edx, eax
	mov	ecx, 2
	call	print_hex
	PS	ec_msg_eq
	mov	eax, [ec_k]
	lea	rcx, [ec_hist]
	mov	edx, [rcx + rax*4]
	mov	ecx, 4
	call	print_hex
	PS	ec_msg_sp
	inc	dword [ec_k]
	jmp	ec_dg_hl
ec_dg_hend:
	PS	newline
	PS	ec_msg_hidn
	mov	edx, [ec_hid_all]
	mov	ecx, 8
	call	print_hex
	PS	ec_msg_candn
	mov	edx, [ec_cnt]
	mov	ecx, 4
	call	print_hex
	PS	newline
	ret
