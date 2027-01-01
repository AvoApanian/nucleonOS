
search_loop:
	cmp	rcx, 0
	je	acpi_not_found

	cmp	dword [rbx + 0], 0x8868E871
	jne	next_entry

	cmp	word [rbx + 4], 0xE4F1
	jne	next_entry

	cmp	word [rbx + 6], 0x11D3
	jne	next_entry

	cmp	byte [rbx + 8], 0xBC
	jne	next_entry

	cmp	byte [rbx + 9], 0x22
	jne	next_entry

	cmp	byte [rbx + 10], 0x00
	jne	next_entry

	cmp	byte [rbx + 11], 0x80
	jne	next_entry

	cmp	byte [rbx + 12], 0xC7
	jne	next_entry

	cmp	byte [rbx + 13], 0x3C
	jne	next_entry

	cmp	byte [rbx + 14], 0x88
	jne	next_entry

	cmp	byte [rbx + 15], 0x81
	jne	next_entry

	mov	r14, [rbx + 16]

	cmp	dword [r14 + 0], 0x20445352
	jne	rsdp_invalid

	cmp	dword [r14 + 4], 0x20525450
	jne	rsdp_invalid

	lea	rdx, [acpiFound]
	call	print_str

	xor	eax, eax
	xor	ecx, ecx
rsdp_csum_loop:
	cmp	ecx, 20
	jae	rsdp_csum_done
	movzx	edx, byte [r14 + rcx]
	add	al, dl
	inc	ecx
	jmp	rsdp_csum_loop
rsdp_csum_done:
	test	al, al
	jnz	rsdp_invalid

	lea	rdx, [rsdpValid]
	call	print_str

	movzx	eax, byte [r14 + 15]
	cmp	eax, 2
	jb	rsdp_no_xsdt

	mov	eax, [r14 + 20]
	cmp	eax, 36
	jb	rsdp_no_xsdt

	cmp	eax, 0x00100000
	ja	rsdp_invalid

	mov	r10, r14
	mov	r11d, eax
	xor	eax, eax
	xor	ecx, ecx
rsdp_ext_csum_loop:
	cmp	ecx, r11d
	jae	rsdp_ext_csum_done
	movzx	edx, byte [r10 + rcx]
	add	al, dl
	inc	ecx
	jmp	rsdp_ext_csum_loop
rsdp_ext_csum_done:
	test	al, al
	jnz	rsdp_invalid

	mov	r15, [r14 + 24]

	test	r15, r15
	jz	xsdt_invalid

	cmp	dword [r15 + 0], 0x54445358
	jne	xsdt_invalid

	lea	rdx, [xsdtValid]
	call	print_str

	mov	eax, [r15 + 4]

	cmp	eax, 36
	jb	xsdt_invalid

	cmp	eax, 0x00100000
	ja	xsdt_invalid

	mov	r10, r15
	mov	r11d, eax
	xor	eax, eax
	xor	ecx, ecx
xsdt_csum_loop:
	cmp	ecx, r11d
	jae	xsdt_csum_done
	movzx	edx, byte [r10 + rcx]
	add	al, dl
	inc	ecx
	jmp	xsdt_csum_loop
xsdt_csum_done:
	test	al, al
	jnz	xsdt_invalid

	mov	[acpi_xsdt_ptr], r15

	mov	eax, r11d
	sub	eax, 36
	shr	eax, 3
	mov	r14d, eax

	lea	rdx, [xsdtHeaderValid]
	call	print_str

	cmp	r14d, 0
	je	facp_not_found

	lea	rbx, [r15 + 36]

xsdt_loop:
	mov	rax, [rbx]

	test	rax, rax
	jz	xsdt_next

	cmp	dword [rax + 0], 0x50434146
	je	facp_found

xsdt_next:
	add	rbx, 8
	dec	r14d

	cmp	r14d, 0
	jne	xsdt_loop

	jmp	facp_not_found
