; =====================================================================
; memmap.asm - rapport "UEFI MEMORY MAP" (LECTURE SEULE)
;
; But : savoir ce que le firmware met a notre disposition AVANT de toucher
; a une region SystemMemory declaree par l'AML (ERAM, ERM2, OEDG ...).
;
; Ce module :
;   - appelle BootServices->GetMemoryMap (aucun ExitBootServices),
;   - affiche statut / taille / taille de descripteur / version / nombre,
;   - pour chaque OperationRegion SystemMemory declaree sous le device EC,
;     indique si l'adresse est couverte par un descripteur de la carte,
;   - liste les descripteurs situes au-dessus de 0xE0000000.
;
; Il NE LIT AUCUNE adresse de ces regions, n'execute aucune methode AML,
; n'envoie aucune commande a l'EC. Les adresses viennent du namespace, pas
; d'une constante codee en dur.
;
; entree mm_run : rcx = EFI_SYSTEM_TABLE*   (r12 dans efiMain)
; =====================================================================
section .text

MM_BUF_SIZE equ 0x20000
MM_MMIO_FLOOR equ 0xE0000000
EFI_BUFFER_TOO_SMALL_LO equ 5

mm_run:
	push	rbx
	push	rsi
	push	rdi
	sub	rsp, 0x40

	mov	rax, [rcx + 96]               ; BootServices
	mov	[mm_bs], rax

	lea	rdx, [mm_msg_hdr]
	call	print_str

	mov	qword [mm_size], MM_BUF_SIZE
	mov	qword [mm_key], 0
	mov	qword [mm_dsz], 0
	mov	dword [mm_ver], 0

	mov	rax, [mm_bs]
	lea	rcx, [mm_size]
	lea	rdx, [mm_buf]
	lea	r8,  [mm_key]
	lea	r9,  [mm_dsz]
	lea	r10, [mm_ver]
	mov	[rsp + 32], r10
	call	[rax + 0x38]                  ; GetMemoryMap
	mov	[mm_status], rax

	lea	rdx, [mm_msg_status]
	call	print_str
	mov	rdx, [mm_status]
	mov	ecx, 16
	call	print_hex
	lea	rdx, [mm_msg_size]
	call	print_str
	mov	rdx, [mm_size]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [mm_msg_dsz]
	call	print_str
	mov	rdx, [mm_dsz]
	mov	ecx, 4
	call	print_hex
	lea	rdx, [mm_msg_ver]
	call	print_str
	mov	edx, [mm_ver]
	mov	ecx, 4
	call	print_hex
	lea	rdx, [newline]
	call	print_str

	cmp	qword [mm_status], 0
	jne	mm_run_fail
	call	mm_report
	jmp	mm_run_out
mm_run_fail:
	lea	rdx, [mm_msg_fail]
	call	print_str
mm_run_out:
	call	err_recap
	add	rsp, 0x40
	pop	rdi
	pop	rsi
	pop	rbx
	ret

; ---------------------------------------------------------------------
; mm_report : travaille uniquement sur mm_buf / mm_size / mm_dsz
; (separe de mm_run pour pouvoir etre teste hors firmware)
; ---------------------------------------------------------------------
mm_report:
	; descripteur plausible ?
	cmp	qword [mm_dsz], 40
	jb	mm_rep_bad
	cmp	qword [mm_dsz], 4096
	ja	mm_rep_bad
	mov	rax, [mm_size]
	xor	edx, edx
	div	qword [mm_dsz]
	mov	[mm_count], rax

	lea	rdx, [mm_msg_count]
	call	print_str
	mov	rdx, [mm_count]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [newline]
	call	print_str
	lea	rdx, [mm_msg_legend]
	call	print_str

	call	mm_regions
	call	mm_list_high
	ret
mm_rep_bad:
	lea	rdx, [mm_msg_baddsz]
	call	print_str
	ret

; affiche un descripteur (rsi). Ne depend d'aucun registre preserve par print_*.
mm_dump_desc:
	mov	[mm_cur2], rsi
	lea	rdx, [mm_msg_type]
	call	print_str
	mov	rsi, [mm_cur2]
	mov	edx, [rsi]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [mm_msg_start]
	call	print_str
	mov	rsi, [mm_cur2]
	mov	rdx, [rsi + 8]
	mov	ecx, 16
	call	print_hex
	lea	rdx, [mm_msg_pages]
	call	print_str
	mov	rsi, [mm_cur2]
	mov	rdx, [rsi + 24]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [mm_msg_attr]
	call	print_str
	mov	rsi, [mm_cur2]
	mov	rdx, [rsi + 32]
	mov	ecx, 16
	call	print_hex
	lea	rdx, [newline]
	call	print_str
	ret

; ---------------------------------------------------------------------
; mm_check : [mm_q_addr], [mm_q_len] -> compare a chaque descripteur
; ---------------------------------------------------------------------
mm_check:
	mov	dword [mm_hit], 0
	lea	rsi, [mm_buf]
	mov	[mm_cur], rsi
mm_chk_loop:
	mov	rsi, [mm_cur]
	lea	rax, [mm_buf]
	add	rax, [mm_size]
	cmp	rsi, rax
	jae	mm_chk_done
	mov	r8, [rsi + 8]                 ; start
	mov	r9, [rsi + 24]                ; pages
	shl	r9, 12
	add	r9, r8                        ; end
	mov	r10, [mm_q_addr]
	mov	r11, r10
	add	r11, [mm_q_len]               ; query end
	cmp	r10, r9
	jae	mm_chk_next
	cmp	r11, r8
	jbe	mm_chk_next
	inc	dword [mm_hit]
	cmp	r10, r8
	jb	mm_chk_part
	cmp	r11, r9
	ja	mm_chk_part
	lea	rdx, [mm_msg_full]
	jmp	mm_chk_print
mm_chk_part:
	lea	rdx, [mm_msg_part]
mm_chk_print:
	call	print_str
	mov	rsi, [mm_cur]
	call	mm_dump_desc
mm_chk_next:
	mov	rsi, [mm_cur]
	add	rsi, [mm_dsz]
	mov	[mm_cur], rsi
	jmp	mm_chk_loop
mm_chk_done:
	cmp	dword [mm_hit], 0
	jne	mm_chk_ret
	lea	rdx, [mm_msg_none]
	call	print_str
mm_chk_ret:
	ret

; ---------------------------------------------------------------------
; regions SystemMemory (espace 0) declarees directement sous le device EC
; ---------------------------------------------------------------------
mm_regions:
	cmp	dword [ec_dev], AML_NODE_NONE
	je	mm_reg_done
	mov	dword [mm_n], 0
mm_reg_scan:
	mov	eax, [mm_n]
	cmp	eax, [aml_node_count]
	jae	mm_reg_done
	call	aml_ns_node_addr
	cmp	byte [rax + AN_TYPE], AML_NODE_OPREGION
	jne	mm_reg_next
	cmp	byte [rax + AN_AUX8], 0
	jne	mm_reg_next
	mov	edx, [rax + AN_PARENT]
	cmp	edx, [ec_dev]
	jne	mm_reg_next
	mov	rdx, [rax + AN_AUX_A]
	mov	[mm_q_addr], rdx
	mov	rdx, [rax + AN_AUX_B]
	mov	[mm_q_len], rdx
	lea	rdx, [mm_msg_check]
	call	print_str
	mov	eax, [mm_n]
	call	aml_ns_build_path
	lea	rdx, [aml_path_buf]
	call	print_str
	lea	rdx, [mm_msg_addr]
	call	print_str
	mov	rdx, [mm_q_addr]
	mov	ecx, 16
	call	print_hex
	lea	rdx, [mm_msg_len]
	call	print_str
	mov	rdx, [mm_q_len]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [newline]
	call	print_str
	call	mm_check
mm_reg_next:
	inc	dword [mm_n]
	jmp	mm_reg_scan
mm_reg_done:
	ret

; ---------------------------------------------------------------------
; descripteurs au-dessus de MM_MMIO_FLOOR (MMIO, reserve, ACPI haut ...)
; ---------------------------------------------------------------------
mm_list_high:
	lea	rdx, [mm_msg_high]
	call	print_str
	lea	rsi, [mm_buf]
	mov	[mm_cur], rsi
mm_hi_loop:
	mov	rsi, [mm_cur]
	lea	rax, [mm_buf]
	add	rax, [mm_size]
	cmp	rsi, rax
	jae	mm_hi_done
	mov	rax, MM_MMIO_FLOOR
	cmp	[rsi + 8], rax
	jb	mm_hi_next
	call	mm_dump_desc
mm_hi_next:
	mov	rsi, [mm_cur]
	add	rsi, [mm_dsz]
	mov	[mm_cur], rsi
	jmp	mm_hi_loop
mm_hi_done:
	ret

; ---------------------------------------------------------------------
; err_recap : rappel des erreurs AML recuperees (journal aml_errlog)
; Pour chaque entree : table, code, offset AML et 8 octets au point d'erreur.
; ---------------------------------------------------------------------
err_recap:
	mov	eax, [aml_err_count]
	test	eax, eax
	jz	err_rc_ret
	lea	rdx, [er_msg_hdr]
	call	print_str
	mov	edx, [aml_err_count]
	mov	ecx, 8
	call	print_hex
	lea	rdx, [newline]
	call	print_str
	mov	dword [er_i], 0
err_rc_loop:
	mov	eax, [er_i]
	cmp	eax, 32
	jae	err_rc_ret
	cmp	eax, [aml_err_count]
	jae	err_rc_ret
	shl	rax, 5
	lea	rsi, [aml_errlog]
	add	rsi, rax
	mov	[er_ptr], rsi
	lea	rdx, [er_msg_tbl]
	call	print_str
	mov	rsi, [er_ptr]
	mov	edx, [rsi + 16]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [er_msg_code]
	call	print_str
	mov	rsi, [er_ptr]
	mov	edx, [rsi + 20]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [er_msg_off]
	call	print_str
	mov	rsi, [er_ptr]
	mov	rdx, [rsi]                    ; adresse absolue de l'erreur
	sub	rdx, [rsi + 8]                ; - debut de table = offset AML
	mov	ecx, 8
	call	print_hex
	lea	rdx, [er_msg_in]
	call	print_str
	mov	rsi, [er_ptr]
	mov	eax, [rsi + 24]
	call	aml_ns_build_path
	lea	rdx, [aml_path_buf]
	call	print_str
	lea	rdx, [er_msg_bytes]
	call	print_str
	mov	rsi, [er_ptr]
	mov	rax, [rsi]
	mov	[er_byte], rax
	mov	dword [er_k], 0
err_rc_bytes:
	cmp	dword [er_k], 8
	jae	err_rc_nl
	mov	rax, [er_byte]
	movzx	edx, byte [rax]
	mov	ecx, 2
	call	print_hex
	lea	rdx, [er_msg_sp]
	call	print_str
	inc	qword [er_byte]
	inc	dword [er_k]
	jmp	err_rc_bytes
err_rc_nl:
	lea	rdx, [newline]
	call	print_str
	inc	dword [er_i]
	jmp	err_rc_loop
err_rc_ret:
	ret

section .data
er_msg_hdr:    U16 "AML ERROR RECAP: COUNT="
	dw 0
er_msg_tbl:    U16 "  TABLE="
	dw 0
er_msg_code:   U16 " CODE="
	dw 0
er_msg_off:    U16 " AML OFFSET="
	dw 0
er_msg_in:     U16 " IN "
	dw 0
er_msg_bytes:  U16 " BYTES:"
	dw 0
er_msg_sp:     dw ' ',0
mm_msg_hdr:    U16 "UEFI MEMORY MAP (GetMemoryMap, READ-ONLY, NO MMIO READ)"
	dw 13,10,0
mm_msg_status: U16 "  STATUS="
	dw 0
mm_msg_size:   U16 " MAP SIZE="
	dw 0
mm_msg_dsz:    U16 " DESC SIZE="
	dw 0
mm_msg_ver:    U16 " VERSION="
	dw 0
mm_msg_fail:   U16 "  GetMemoryMap FAILED (0x8000000000000005 = BUFFER_TOO_SMALL): NO CHECK DONE"
	dw 13,10,0
mm_msg_baddsz: U16 "  BAD DESCRIPTOR SIZE: NO CHECK DONE"
	dw 13,10,0
mm_msg_count:  U16 "  DESCRIPTORS="
	dw 0
mm_msg_legend: U16 "  TYPE 0=RESERVED 5=RT_CODE 6=RT_DATA 7=FREE 9=ACPI_RECLAIM 0A=ACPI_NVS 0B=MMIO 0C=MMIO_PORT"
	dw 13,10,0
mm_msg_check:  U16 "MEM CHECK: "
	dw 0
mm_msg_addr:   U16 " ADDR="
	dw 0
mm_msg_len:    U16 " LEN="
	dw 0
mm_msg_full:   U16 "  COVERED:"
	dw 0
mm_msg_part:   U16 "  PARTIAL:"
	dw 0
mm_msg_none:   U16 "  NOT IN UEFI MEMORY MAP (NO DESCRIPTOR OVERLAPS THIS RANGE)"
	dw 13,10,0
mm_msg_high:   U16 "DESCRIPTORS AT OR ABOVE 0xE0000000:"
	dw 13,10,0
mm_msg_type:   U16 " TYPE="
	dw 0
mm_msg_start:  U16 " START="
	dw 0
mm_msg_pages:  U16 " PAGES="
	dw 0
mm_msg_attr:   U16 " ATTR="
	dw 0

section .bss
	alignb 16
mm_buf:     resb MM_BUF_SIZE
mm_bs:      resq 1
mm_size:    resq 1
mm_key:     resq 1
mm_dsz:     resq 1
mm_status:  resq 1
mm_count:   resq 1
mm_cur:     resq 1
mm_cur2:    resq 1
mm_q_addr:  resq 1
mm_q_len:   resq 1
mm_ver:     resd 1
mm_hit:     resd 1
mm_n:       resd 1
er_i:       resd 1
er_k:       resd 1
er_ptr:     resq 1
er_byte:    resq 1
	alignb 16
aml_errlog: resb 32*32
