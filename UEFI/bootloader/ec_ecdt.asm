
ec_find_ecdt:
	mov	rsi, [acpi_xsdt_ptr]
	test	rsi, rsi
	jz	ec_ecdt_none
	mov	ecx, [rsi + 4]
	sub	ecx, 36
	jbe	ec_ecdt_none
	shr	ecx, 3
	lea	rdi, [rsi + 36]
ec_ecdt_loop:
	test	ecx, ecx
	jz	ec_ecdt_none
	mov	rax, [rdi]
	test	rax, rax
	jz	ec_ecdt_next
	cmp	dword [rax], 0x54444345
	je	ec_ecdt_found
ec_ecdt_next:
	add	rdi, 8
	dec	ecx
	jmp	ec_ecdt_loop
ec_ecdt_found:
	cmp	dword [rax + 4], 65
	jb	ec_ecdt_none
	cmp	byte [rax + 36], 1
	jne	ec_ecdt_none
	cmp	byte [rax + 48], 1
	jne	ec_ecdt_none
	mov	rdx, [rax + 40]
	cmp	rdx, 0x10000
	jae	ec_ecdt_none
	mov	[ec_ecdt_cmd], dx
	mov	rdx, [rax + 52]
	cmp	rdx, 0x10000
	jae	ec_ecdt_none
	mov	[ec_ecdt_data], dx
	PS	ec_msg_ecdt
	movzx	edx, word [ec_ecdt_data]
	mov	ecx, 4
	call	print_hex
	PS	ec_msg_cmdp
	movzx	edx, word [ec_ecdt_cmd]
	mov	ecx, 4
	call	print_hex
	PS	newline
	cmp	word [ec_port_data], 0
	jne	ec_ecdt_cmp
	movzx	eax, word [ec_ecdt_data]
	mov	[ec_port_data], ax
	movzx	eax, word [ec_ecdt_cmd]
	mov	[ec_port_cmd], ax
	PS	ec_msg_use_ecdt
	ret
ec_ecdt_cmp:
	movzx	eax, word [ec_ecdt_data]
	cmp	ax, [ec_port_data]
	jne	ec_ecdt_diff
	movzx	eax, word [ec_ecdt_cmd]
	cmp	ax, [ec_port_cmd]
	jne	ec_ecdt_diff
	PS	ec_msg_same
	ret
ec_ecdt_diff:
	PS	ec_msg_diff
	ret
ec_ecdt_none:
	PS	ec_msg_no_ecdt
	ret
