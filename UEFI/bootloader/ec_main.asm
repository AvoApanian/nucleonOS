; ---------------------------------------------------------------------
; Niveau du test EC par les ports (lecture seule, timeouts bornes).
; Les ports viennent de _CRS (jamais codes en dur). Chaque niveau inclut les
; precedents, et un niveau ne s'execute que si le precedent a reussi :
;   0 = aucun acces aux ports
;   1 = lit seulement le registre d'etat (port commande, instruction IN)
;   2 = niveau 1 + UN octet : commande 0x80 (RD_EC) a l'offset 0x00
;   3 = niveau 2 + dump des 256 octets (0x00-0xFF)
; Aucune ecriture dans la memoire de l'EC n'est jamais faite (pas de 0x81).
; ---------------------------------------------------------------------
%define EC_TEST_STAGE 1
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
%if EC_TEST_STAGE >= 1
	call	ec_port_test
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
