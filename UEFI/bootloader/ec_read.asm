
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
	mov	byte [ec_fail_code], 0
	movzx	edx, word [ec_port_cmd]
	in	al, dx
	test	al, 1
	jnz	ec_rb_f1                      ; sortie deja pleine : donnee d'un autre, on n'y touche pas
	call	ec_wait_ibf0
	jc	ec_rb_f2
	movzx	edx, word [ec_port_cmd]
	mov	al, 0x80
	out	dx, al
	call	ec_wait_ibf0
	jc	ec_rb_f3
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
	jmp	ec_rb_f4
ec_rb_got:
	movzx	edx, word [ec_port_data]
	in	al, dx
	clc
	ret
ec_rb_f1:
	mov	byte [ec_fail_code], 1
	jmp	ec_rb_fail
ec_rb_f2:
	mov	byte [ec_fail_code], 2
	jmp	ec_rb_fail
ec_rb_f3:
	mov	byte [ec_fail_code], 3
	jmp	ec_rb_fail
ec_rb_f4:
	mov	byte [ec_fail_code], 4
ec_rb_fail:
	stc
	ret

; =====================================================================
; Test des ports EC en 3 niveaux (voir EC_TEST_STAGE dans ec_main.asm).
; Retour des etapes : CF=1 -> on s'arrete la, CF=0 -> on peut continuer.
; =====================================================================
ec_port_test:
	PS	ec_msg_pt_hdr
	mov	edx, EC_TEST_STAGE
	mov	ecx, 2
	call	print_hex
	PS	newline
	movzx	eax, word [ec_port_data]
	test	eax, eax
	jz	ec_pt_noport
	movzx	ecx, word [ec_port_cmd]
	test	ecx, ecx
	jz	ec_pt_noport
	cmp	eax, ecx
	je	ec_pt_noport
	call	ec_stage1
	jc	ec_pt_end
%if EC_TEST_STAGE >= 2
	call	ec_stage2
	jc	ec_pt_end
%endif
%if EC_TEST_STAGE >= 3
	call	ec_read_all
%endif
ec_pt_end:
	ret
ec_pt_noport:
	PS	ec_msg_noport
	ret

; ---- etape 1 : registre d'etat seulement (IN, aucune ecriture) ----
ec_stage1:
	PS	ec_msg_st1
	mov	dword [ec_k], 0
ec_s1_loop:
	movzx	edx, word [ec_port_cmd]
	in	al, dx
	mov	[ec_status], al
	PS	ec_msg_sp2
	movzx	edx, byte [ec_status]
	mov	ecx, 2
	call	print_hex
	mov	ecx, 20000                    ; courte pause entre deux echantillons
ec_s1_dly:
	pause
	dec	ecx
	jnz	ec_s1_dly
	inc	dword [ec_k]
	cmp	dword [ec_k], 3
	jb	ec_s1_loop
	PS	newline
	call	ec_print_flags
	cmp	byte [ec_status], 0xFF
	je	ec_s1_absent
	clc
	ret
ec_s1_absent:
	PS	ec_msg_absent
	stc
	ret

; decode [ec_status] : OBF bit0, IBF bit1, CMD bit3, BURST bit4, SCI bit5, SMI bit6
ec_print_flags:
	PS	ec_msg_stflags
	test	byte [ec_status], 0x7B
	jnz	ec_pf_some
	PS	ec_msg_none
ec_pf_some:
	test	byte [ec_status], 0x01
	jz	ec_pf_1
	PS	ec_msg_f_obf
ec_pf_1:
	test	byte [ec_status], 0x02
	jz	ec_pf_2
	PS	ec_msg_f_ibf
ec_pf_2:
	test	byte [ec_status], 0x08
	jz	ec_pf_3
	PS	ec_msg_f_cmd
ec_pf_3:
	test	byte [ec_status], 0x10
	jz	ec_pf_4
	PS	ec_msg_f_burst
ec_pf_4:
	test	byte [ec_status], 0x20
	jz	ec_pf_5
	PS	ec_msg_f_sci
ec_pf_5:
	test	byte [ec_status], 0x40
	jz	ec_pf_6
	PS	ec_msg_f_smi
ec_pf_6:
	PS	newline
	ret

; ---- etape 2 : UN octet, commande 0x80, offset 0x00 ----
ec_stage2:
	PS	ec_msg_st2
	xor	eax, eax
	call	ec_read_byte
	jc	ec_s2_fail
	movzx	eax, al
	mov	[ec_val], rax
	PS	ec_msg_st2_ok
	mov	rdx, [ec_val]
	mov	ecx, 2
	call	print_hex
	PS	newline
	call	ec_print_status_after
	clc
	ret
ec_s2_fail:
	PS	ec_msg_st2_fail
	movzx	edx, byte [ec_fail_code]
	mov	ecx, 2
	call	print_hex
	movzx	eax, byte [ec_fail_code]
	lea	rdx, [ec_msg_fc1]
	cmp	al, 1
	je	ec_s2_msg
	lea	rdx, [ec_msg_fc2]
	cmp	al, 2
	je	ec_s2_msg
	lea	rdx, [ec_msg_fc3]
	cmp	al, 3
	je	ec_s2_msg
	lea	rdx, [ec_msg_fc4]
ec_s2_msg:
	call	print_str
	call	ec_print_status_after
	stc
	ret

ec_print_status_after:
	PS	ec_msg_st_after
	movzx	edx, word [ec_port_cmd]
	in	al, dx
	mov	[ec_status], al
	movzx	edx, byte [ec_status]
	mov	ecx, 2
	call	print_hex
	call	ec_print_flags
	ret

