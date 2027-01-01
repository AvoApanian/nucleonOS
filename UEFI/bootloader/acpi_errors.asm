
acpi_not_found:
	lea	rdx, [acpiNotFound]
	call	print_str
	jmp	enter_ui

rsdp_invalid:
	lea	rdx, [rsdpInvalid]
	call	print_str
	jmp	enter_ui

xsdt_invalid:
	lea	rdx, [xsdtInvalid]
	call	print_str
	jmp	enter_ui

facp_not_found:
	lea	rdx, [facpNotFound]
	call	print_str
	jmp	enter_ui

dsdt_not_found:
	lea	rdx, [dsdtNotFound]
	call	print_str
	jmp	enter_ui

dsdt_invalid:
	lea	rdx, [dsdtInvalid]
	call	print_str
	jmp	enter_ui

dsdt_length_invalid:
	lea	rdx, [dsdtLengthInvalid]
	call	print_str
	jmp	enter_ui

dsdt_checksum_invalid:
	lea	rdx, [dsdtChecksumInvalid]
	call	print_str
	jmp	enter_ui
