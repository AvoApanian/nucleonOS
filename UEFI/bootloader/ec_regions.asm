
ec_regions:
	mov	dword [ec_i], 0
ec_reg_scan:
	mov	eax, [ec_i]
	cmp	eax, [aml_node_count]
	jae	ec_reg_done
	call	aml_ns_node_addr
	cmp	byte [rax + AN_TYPE], AML_NODE_OPREGION
	jne	ec_reg_next
	cmp	byte [rax + AN_AUX8], 3
	je	ec_reg_take
	; region de n'importe quel espace, mais declaree directement sous le device EC
	mov	edx, [rax + AN_PARENT]
	cmp	edx, [ec_dev]
	jne	ec_reg_next
ec_reg_take:
	mov	rdx, [rax + AN_AUX_A]
	mov	[ec_reg_off], rdx
	PS	ec_msg_region
	mov	eax, [ec_i]
	call	aml_ns_build_path
	PS	aml_path_buf
	PS	ec_msg_off
	PH	[ec_reg_off], 8
	PS	ec_msg_len
	mov	eax, [ec_i]
	call	aml_ns_node_addr
	PH	[rax + AN_AUX_B], 8
	PS	ec_msg_space
	mov	eax, [ec_i]
	call	aml_ns_node_addr
	movzx	edx, byte [rax + AN_AUX8]
	mov	ecx, 2
	call	print_hex
	PS	newline
	mov	dword [ec_j], 0
ec_fld_scan:
	mov	eax, [ec_j]
	cmp	eax, [aml_node_count]
	jae	ec_reg_next
	call	aml_ns_node_addr
	cmp	byte [rax + AN_TYPE], AML_NODE_FIELD
	jne	ec_fld_next
	mov	edx, [rax + AN_VALUE]
	cmp	edx, [ec_i]
	jne	ec_fld_next
	PS	ec_msg_field
	mov	eax, [ec_j]
	call	aml_ns_build_path
	PS	aml_path_buf
	PS	ec_msg_bitoff
	mov	eax, [ec_j]
	call	aml_ns_node_addr
	PH	[rax + AN_AUX_A], 8
	PS	ec_msg_width
	mov	eax, [ec_j]
	call	aml_ns_node_addr
	PH	[rax + AN_AUX_B], 8
	PS	ec_msg_flags
	mov	eax, [ec_j]
	call	aml_ns_node_addr
	movzx	edx, byte [rax + AN_AUX8]
	mov	ecx, 2
	call	print_hex
	PS	newline
ec_fld_next:
	inc	dword [ec_j]
	jmp	ec_fld_scan
ec_reg_next:
	inc	dword [ec_i]
	jmp	ec_reg_scan
ec_reg_done:
	ret
