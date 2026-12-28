%define EC_READ_ENABLE 0
EC_TIMEOUT   equ 0x40000
EC_HID_PNP0C09 equ 0x090CD041
EC_MAX_FIELD_READS equ 1024

%macro PS 1
	lea	rdx, [%1]
	call	print_str
%endmacro

%macro PH 2
	mov	rdx, %1
	mov	ecx, %2
	call	print_hex
%endmacro

ec_run:
	call	ec_report
%if EC_READ_ENABLE
	call	ec_read_all
%else
	PS	ec_msg_read_off
%endif
	ret

ec_report:
	PS	ec_msg_hdr
	PS	ec_msg_build
	mov	edx, [aml_node_count]
	mov	ecx, 8
	call	print_hex
	PS	ec_msg_berr
	mov	edx, [aml_err_count]
	mov	ecx, 8
	call	print_hex
	PS	newline
	mov	word [ec_port_data], 0
	mov	word [ec_port_cmd], 0
	mov	dword [ec_io_count], 0
	mov	dword [ec_i], 0

ec_dev_scan:
	mov	eax, [ec_i]
	cmp	eax, [aml_node_count]
	jae	ec_dev_done
	call	aml_ns_node_addr
	cmp	dword [rax + AN_NAME], '_HID'
	jne	ec_dev_next
	cmp	byte [rax + AN_TYPE], AML_NODE_NAME
	jne	ec_dev_next
	cmp	byte [rax + AN_VKIND], AML_VK_INT
	jne	ec_dev_next
	cmp	dword [rax + AN_VALUE], EC_HID_PNP0C09
	jne	ec_dev_next
	mov	eax, [rax + AN_PARENT]
	mov	[ec_dev], eax
	PS	ec_msg_dev
	mov	eax, [ec_dev]
	call	aml_ns_build_path
	PS	aml_path_buf
	PS	newline
	call	ec_crs_for_dev
ec_dev_next:
	inc	dword [ec_i]
	jmp	ec_dev_scan

ec_dev_done:
	cmp	dword [ec_io_count], 2
	jb	ec_no_crs_ports
	movzx	eax, word [ec_io_ports]
	mov	[ec_port_data], ax
	movzx	eax, word [ec_io_ports + 2]
	mov	[ec_port_cmd], ax
	PS	ec_msg_crs
	movzx	edx, word [ec_port_data]
	mov	ecx, 4
	call	print_hex
	PS	ec_msg_cmdp
	movzx	edx, word [ec_port_cmd]
	mov	ecx, 4
	call	print_hex
	PS	newline
	jmp	ec_after_crs
ec_no_crs_ports:
	PS	ec_msg_no_crs
ec_after_crs:
	call	ec_find_ecdt
	call	ec_regions
	call	ec_diag
	ret

ec_crs_for_dev:
	mov	ecx, [ec_dev]
	lea	rsi, [ec_nm_crs]
	call	aml_ns_lookup_child
	cmp	eax, AML_NODE_NONE
	je	ec_crs_none
	call	aml_ns_node_addr
	cmp	byte [rax + AN_TYPE], AML_NODE_METHOD
	je	ec_crs_method
	cmp	byte [rax + AN_VKIND], AML_VK_BUFFER
	jne	ec_crs_none
	mov	rsi, [rax + AN_AUX_A]
	mov	rdi, [rax + AN_AUX_B]
	call	ec_parse_resources
	ret

; _CRS declare comme Method : on ne l'execute pas. On cherche dans son corps
; (borne [AN_AUX_A, AN_AUX_B)) le motif statique  Name(xxxx, Buffer(...)) :
;     08 n n n n 11 <pkglen> <size> <descripteurs...>
; puis on decode les descripteurs. Lecture seule, aucune execution AML.
ec_crs_method:
	mov	rsi, [rax + AN_AUX_A]
	mov	rdi, [rax + AN_AUX_B]
ec_crs_m_scan:
	lea	rdx, [rsi + 6]
	cmp	rdx, rdi
	jae	ec_crs_none
	cmp	byte [rsi], 0x08
	jne	ec_crs_m_next
	cmp	byte [rsi + 5], 0x11
	jne	ec_crs_m_next
	lea	rsi, [rsi + 6]
	push	rdi
	call	ec_parse_resources
	pop	rdi
	PS	ec_msg_crs_meth
	ret
ec_crs_m_next:
	inc	rsi
	jmp	ec_crs_m_scan
ec_crs_none:
	PS	ec_msg_crs_dyn
	ret

ec_parse_resources:
	cmp	rsi, rdi
	jae	ec_pr_done
	movzx	eax, byte [rsi]
	shr	eax, 6
	lea	rsi, [rsi + rax + 1]
	cmp	rsi, rdi
	jae	ec_pr_done
	movzx	eax, byte [rsi]
	cmp	al, 0x0A
	je	ec_pr_b
	cmp	al, 0x0B
	je	ec_pr_w
	cmp	al, 0x0C
	je	ec_pr_d
	cmp	al, 0x00
	je	ec_pr_z
	cmp	al, 0x01
	je	ec_pr_z
	jmp	ec_pr_done
ec_pr_b:
	add	rsi, 2
	jmp	ec_pr_desc
ec_pr_w:
	add	rsi, 3
	jmp	ec_pr_desc
ec_pr_d:
	add	rsi, 5
	jmp	ec_pr_desc
ec_pr_z:
	inc	rsi
ec_pr_desc:
	cmp	rsi, rdi
	jae	ec_pr_done
	movzx	eax, byte [rsi]
	test	al, 0x80
	jnz	ec_pr_large
	mov	ecx, eax
	and	ecx, 7
	shr	eax, 3
	and	eax, 0x0F
	cmp	eax, 0x0F
	je	ec_pr_done
	cmp	eax, 8
	jne	ec_pr_small_skip
	cmp	ecx, 7
	jb	ec_pr_small_skip
	lea	rdx, [rsi + 8]
	cmp	rdx, rdi
	ja	ec_pr_done
	movzx	edx, word [rsi + 2]
	mov	r8d, [ec_io_count]
	cmp	r8d, 2
	jae	ec_pr_small_skip
	lea	r9, [ec_io_ports]
	mov	[r9 + r8*2], dx
	inc	dword [ec_io_count]
ec_pr_small_skip:
	lea	rsi, [rsi + rcx + 1]
	jmp	ec_pr_desc
ec_pr_large:
	lea	rdx, [rsi + 3]
	cmp	rdx, rdi
	ja	ec_pr_done
	movzx	ecx, word [rsi + 1]
	lea	rsi, [rsi + rcx + 3]
	jmp	ec_pr_desc
ec_pr_done:
	ret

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

ec_read_all:
	movzx	eax, word [ec_port_data]
	test	eax, eax
	jz	ec_ra_noport
	movzx	ecx, word [ec_port_cmd]
	test	ecx, ecx
	jz	ec_ra_noport
	cmp	eax, ecx
	je	ec_ra_noport
	movzx	edx, word [ec_port_cmd]
	in	al, dx
	cmp	al, 0xFF
	je	ec_ra_absent
	PS	ec_msg_dump
	mov	dword [ec_i], 0
ec_ra_row:
	cmp	dword [ec_i], 256
	jae	ec_ra_fields
	lea	rdi, [ec_row]
	mov	eax, [ec_i]
	call	ec_put_hex2
	mov	word [rdi], ':'
	mov	word [rdi + 2], ' '
	add	rdi, 4
	mov	dword [ec_j], 0
ec_ra_col:
	mov	eax, [ec_i]
	add	eax, [ec_j]
	mov	[ec_saved_rdi], rdi
	call	ec_read_byte
	mov	rdi, [ec_saved_rdi]
	jc	ec_ra_fail
	call	ec_put_hex2
	mov	word [rdi], ' '
	add	rdi, 2
	inc	dword [ec_j]
	cmp	dword [ec_j], 16
	jb	ec_ra_col
	mov	word [rdi], 13
	mov	word [rdi + 2], 10
	mov	word [rdi + 4], 0
	PS	ec_row
	add	dword [ec_i], 16
	jmp	ec_ra_row

ec_ra_fields:
	PS	ec_msg_values
	mov	dword [ec_cnt], 0
	mov	dword [ec_i], 0
ec_rf_reg:
	mov	eax, [ec_i]
	cmp	eax, [aml_node_count]
	jae	ec_ra_end
	call	aml_ns_node_addr
	cmp	byte [rax + AN_TYPE], AML_NODE_OPREGION
	jne	ec_rf_regnext
	cmp	byte [rax + AN_AUX8], 3
	jne	ec_rf_regnext
	mov	rdx, [rax + AN_AUX_A]
	mov	[ec_reg_off], rdx
	mov	dword [ec_j], 0
ec_rf_fld:
	mov	eax, [ec_j]
	cmp	eax, [aml_node_count]
	jae	ec_rf_regnext
	call	aml_ns_node_addr
	cmp	byte [rax + AN_TYPE], AML_NODE_FIELD
	jne	ec_rf_fldnext
	mov	edx, [rax + AN_VALUE]
	cmp	edx, [ec_i]
	jne	ec_rf_fldnext
	mov	rcx, [rax + AN_AUX_A]
	mov	rdx, [rax + AN_AUX_B]
	test	ecx, 7
	jnz	ec_rf_fldnext
	test	edx, 7
	jnz	ec_rf_fldnext
	test	rdx, rdx
	jz	ec_rf_fldnext
	cmp	rdx, 64
	ja	ec_rf_fldnext
	shr	rcx, 3
	add	rcx, [ec_reg_off]
	shr	rdx, 3
	lea	r8, [rcx + rdx]
	cmp	r8, 0x100
	ja	ec_rf_fldnext
	cmp	dword [ec_cnt], EC_MAX_FIELD_READS
	jae	ec_ra_end
	inc	dword [ec_cnt]
	mov	[ec_addr], ecx
	mov	[ec_nbytes], edx
	mov	qword [ec_val], 0
	mov	dword [ec_k], 0
ec_rf_byte:
	mov	eax, [ec_k]
	cmp	eax, [ec_nbytes]
	jae	ec_rf_print
	add	eax, [ec_addr]
	call	ec_read_byte
	jc	ec_ra_fail
	movzx	eax, al
	mov	ecx, [ec_k]
	shl	ecx, 3
	shl	rax, cl
	or	[ec_val], rax
	inc	dword [ec_k]
	jmp	ec_rf_byte
ec_rf_print:
	mov	eax, [ec_j]
	call	aml_ns_build_path
	PS	aml_path_buf
	PS	ec_msg_eq
	mov	ecx, [ec_nbytes]
	shl	ecx, 1
	mov	rdx, [ec_val]
	call	print_hex
	PS	newline
ec_rf_fldnext:
	inc	dword [ec_j]
	jmp	ec_rf_fld
ec_rf_regnext:
	inc	dword [ec_i]
	jmp	ec_rf_reg
ec_ra_end:
	ret
ec_ra_noport:
	PS	ec_msg_noport
	ret
ec_ra_absent:
	PS	ec_msg_absent
	ret
ec_ra_fail:
	PS	ec_msg_fail
	ret

ec_put_hex2:
	push	rax
	lea	rdx, [ec_hexdigits]
	mov	ecx, eax
	shr	ecx, 4
	and	ecx, 0x0F
	movzx	ecx, byte [rdx + rcx]
	mov	[rdi], cx
	pop	rax
	and	eax, 0x0F
	movzx	ecx, byte [rdx + rax]
	mov	[rdi + 2], cx
	add	rdi, 4
	ret

ec_wait_ibf0:
	movzx	edx, word [ec_port_cmd]
	mov	ecx, EC_TIMEOUT
ec_wi_loop:
	in	al, dx
	test	al, 2
	jz	ec_wi_ok
	pause
	dec	ecx
	jnz	ec_wi_loop
	stc
	ret
ec_wi_ok:
	clc
	ret

ec_read_byte:
	mov	[ec_rd_off], al
	movzx	edx, word [ec_port_cmd]
	in	al, dx
	test	al, 1
	jnz	ec_rb_fail
	call	ec_wait_ibf0
	jc	ec_rb_fail
	movzx	edx, word [ec_port_cmd]
	mov	al, 0x80
	out	dx, al
	call	ec_wait_ibf0
	jc	ec_rb_fail
	movzx	edx, word [ec_port_data]
	mov	al, [ec_rd_off]
	out	dx, al
	movzx	edx, word [ec_port_cmd]
	mov	ecx, EC_TIMEOUT
ec_rb_obf:
	in	al, dx
	test	al, 1
	jnz	ec_rb_got
	pause
	dec	ecx
	jnz	ec_rb_obf
	jmp	ec_rb_fail
ec_rb_got:
	movzx	edx, word [ec_port_data]
	in	al, dx
	clc
	ret
ec_rb_fail:
	stc
	ret

section .data
ec_msg_diag:  U16 "EC DIAGNOSTIC:"
	dw 13,10,0
ec_msg_cand:  U16 "  CANDIDATE DEVICE: "
	dw 0
ec_msg_child: U16 "    CHILD: "
	dw 0
ec_msg_type:  U16 " TYPE="
	dw 0
ec_msg_hist:  U16 "  OPREGION COUNT BY SPACE (8=OTHER): "
	dw 0
ec_msg_sp:    U16 " "
	dw 0
ec_msg_hidn:  U16 "  _HID/_CID NAMES TOTAL="
	dw 0
ec_msg_candn: U16 " EC-NAMED DEVICES="
	dw 0
ec_hexdigits: db "0123456789ABCDEF"
ec_nm_crs: db "_CRS"
ec_msg_hdr:      U16 "EC REPORT"
	dw 13,10,0
ec_msg_dev:      U16 "EC DEVICE (PNP0C09): "
	dw 0
ec_msg_crs:      U16 "EC PORTS FROM _CRS: DATA="
	dw 0
ec_msg_cmdp:     U16 " CMD="
	dw 0
ec_msg_no_crs:   U16 "EC: NO STATIC _CRS I/O PORTS FOUND"
	dw 13,10,0
ec_msg_space:    U16 " SPACE="
	dw 0
ec_msg_build:    U16 "EC BUILD 20261229-D (+UEFI MEMMAP REPORT) NODES="
	dw 0
ec_msg_berr:     U16 " ERRORS="
	dw 0
ec_msg_crs_meth: U16 "EC: _CRS IS A METHOD - STATIC BUFFER READ (NOT EXECUTED)"
	dw 13,10,0
ec_msg_crs_dyn:  U16 "EC: _CRS MISSING OR NOT A STATIC BUFFER"
	dw 13,10,0
ec_msg_ecdt:     U16 "EC PORTS FROM ECDT: DATA="
	dw 0
ec_msg_use_ecdt: U16 "EC: USING ECDT PORTS"
	dw 13,10,0
ec_msg_same:     U16 "EC: ECDT AND _CRS PORTS AGREE"
	dw 13,10,0
ec_msg_diff:     U16 "EC: WARNING ECDT AND _CRS PORTS DIFFER (USING _CRS)"
	dw 13,10,0
ec_msg_no_ecdt:  U16 "EC: NO USABLE ECDT"
	dw 13,10,0
ec_msg_region:   U16 "EC REGION: "
	dw 0
ec_msg_off:      U16 " OFFSET="
	dw 0
ec_msg_len:      U16 " LENGTH="
	dw 0
ec_msg_field:    U16 "  EC FIELD: "
	dw 0
ec_msg_bitoff:   U16 " BITOFF="
	dw 0
ec_msg_width:    U16 " WIDTH="
	dw 0
ec_msg_flags:    U16 " FLAGS="
	dw 0
ec_msg_eq:       U16 " = "
	dw 0
ec_msg_read_off: U16 "EC READ DISABLED (set EC_READ_ENABLE to 1 in ec.asm)"
	dw 13,10,0
ec_msg_dump:     U16 "EC RAW DUMP (READ ONLY, CMD 0x80):"
	dw 13,10,0
ec_msg_values:   U16 "EC FIELD VALUES:"
	dw 13,10,0
ec_msg_noport:   U16 "EC: NO VALID PORTS, READ ABORTED"
	dw 13,10,0
ec_msg_absent:   U16 "EC: STATUS PORT READS 0xFF, NO EC, READ ABORTED"
	dw 13,10,0
ec_msg_fail:     U16 "EC: READ FAILED (TIMEOUT OR PENDING OUTPUT), ABORTED"
	dw 13,10,0

section .bss
alignb 8
acpi_xsdt_ptr:   resq 1
ec_reg_off:      resq 1
ec_val:          resq 1
ec_saved_rdi:    resq 1
ec_io_ports:     resw 2
ec_port_data:    resw 1
ec_port_cmd:     resw 1
ec_ecdt_data:    resw 1
ec_ecdt_cmd:     resw 1
alignb 4
ec_io_count:     resd 1
ec_i:            resd 1
ec_j:            resd 1
ec_k:            resd 1
ec_dev:          resd 1
ec_cnt:          resd 1
ec_addr:         resd 1
ec_nbytes:       resd 1
ec_rd_off:       resb 1
alignb 4
ec_hid_all:      resd 1
ec_hist:         resd 9
alignb 2
ec_row:          resw 96
