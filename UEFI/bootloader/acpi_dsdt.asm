
rsdp_no_xsdt:
	lea	rdx, [rsdpNoXsdt]
	call	print_str
	jmp	enter_ui

facp_found:
	mov	r15, rax

	lea	rdx, [facpFound]
	call	print_str

	mov	r10d, [r15 + 4]
	cmp	r10d, 44
	jb	dsdt_not_found

	mov	rbx, 0

	cmp	r10d, 148
	jb	facp_use_32bit_dsdt

	mov	rbx, [r15 + 140]

facp_use_32bit_dsdt:
	cmp	rbx, 0
	jne	dsdt_address_ready

	mov	eax, [r15 + 40]
	mov	ebx, eax

	cmp	rbx, 0
	je	dsdt_not_found

dsdt_address_ready:
	mov	r14, rbx

	lea	rdx, [dsdtAddressFound]
	call	print_str

	cmp	dword [r14 + 0], 0x54445344
	jne	dsdt_invalid

	lea	rdx, [dsdtValid]
	call	print_str

	mov	r15d, [r14 + 4]

	cmp	r15d, 36
	jb	dsdt_length_invalid

	cmp	r15d, 0x00800000
	ja	dsdt_length_invalid

	lea	rdx, [dsdtLengthLabel]
	call	print_str

	mov	edx, r15d
	mov	ecx, 8
	lea	rdi, [lengthBuf]
	call	hex_to_utf16

	lea	rdx, [lengthBuf]
	call	print_str

	lea	rdx, [newline]
	call	print_str

	xor	eax, eax
	xor	ecx, ecx

checksum_loop:
	cmp	ecx, r15d
	jae	checksum_done

	movzx	edx, byte [r14 + rcx]
	add	al, dl
	inc	ecx

	jmp	checksum_loop

checksum_done:
	test	al, al
	jnz	dsdt_checksum_invalid

	lea	rdx, [dsdtChecksumValid]
	call	print_str

	lea	rbx, [r14 + 36]
	sub	r15d, 36

	lea	rdx, [amlAddressLabel]
	call	print_str

	mov	rdx, rbx
	mov	ecx, 16
	lea	rdi, [addrBuf]
	call	hex_to_utf16

	lea	rdx, [addrBuf]
	call	print_str

	lea	rdx, [newline]
	call	print_str

	lea	rdx, [amlSizeLabel]
	call	print_str

	mov	edx, r15d
	mov	ecx, 8
	lea	rdi, [sizeBuf]
	call	hex_to_utf16

	lea	rdx, [sizeBuf]
	call	print_str

	lea	rdx, [newline]
	call	print_str

	cmp	r15d, 0
	je	enter_ui

	call	aml_dump

	call	ec_run

	mov	rcx, r12
	call	mm_run

	jmp	enter_ui

next_entry:
	add	rbx, 24
	dec	rcx
	jmp	search_loop
