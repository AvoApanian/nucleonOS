; =====================================================================
;  NAMESPACE : primitives
; =====================================================================

; ecx = type, rsi = ptr 4 octets (ou 0) -> eax = index, rdi = adresse
; clobber: rdx. Erreur: NAMESPACE FULL
aml_namespace_alloc_node:
	mov	eax, [aml_node_count]
	cmp	eax, AML_NODE_MAX
	jae	aml_error_ns_full
	lea	edx, [rax + 1]
	mov	[aml_node_count], edx
	mov	edi, eax
	lea	rdi, [rdi + rdi*2]
	shl	rdi, 4
	lea	rdx, [aml_nodes]
	add	rdi, rdx
	mov	qword [rdi + 0], 0
	mov	qword [rdi + 8], -1          ; parent=NONE, first=NONE
	mov	qword [rdi + 16], -1         ; next=NONE,   last=NONE
	mov	qword [rdi + 24], 0
	mov	qword [rdi + 32], 0
	mov	qword [rdi + 40], 0
	mov	[rdi + AN_TYPE], cl
	test	rsi, rsi
	jz	aml_nsan_noname
	mov	edx, [rsi]
	mov	[rdi + AN_NAME], edx
aml_nsan_noname:
	ret

; eax = index -> rax = adresse. Valide l'index. clobber: rdx
aml_ns_node_addr:
	cmp	eax, [aml_node_count]
	jae	aml_error_invalid_node
	mov	eax, eax
	lea	rax, [rax + rax*2]
	shl	rax, 4
	lea	rdx, [aml_nodes]
	add	rax, rdx
	ret

; ecx = parent, edx = child. clobber: rax, rsi, r10, r11
aml_namespace_attach_child:
	cmp	ecx, edx
	je	aml_error_invalid_node
	mov	r10d, ecx
	mov	r11d, edx
	mov	eax, r10d
	call	aml_ns_node_addr
	mov	rsi, rax                      ; rsi = parent
	mov	eax, r11d
	call	aml_ns_node_addr
	mov	[rax + AN_PARENT], r10d
	mov	dword [rax + AN_NEXT], AML_NODE_NONE
	mov	eax, [rsi + AN_LAST]
	cmp	eax, AML_NODE_NONE
	jne	aml_nsac_tail
	mov	[rsi + AN_FIRST], r11d
	mov	[rsi + AN_LAST], r11d
	ret
aml_nsac_tail:
	call	aml_ns_node_addr              ; eax = ancien dernier
	mov	[rax + AN_NEXT], r11d
	mov	[rsi + AN_LAST], r11d
	ret

; ecx = parent, rsi = ptr nom (4 octets) -> eax = index ou NONE
; clobber: rdx, r8, r9, r10
aml_ns_lookup_child:
	mov	r8d, [rsi]
	mov	r10d, [aml_node_count]
	mov	eax, ecx
	call	aml_ns_node_addr
	mov	eax, [rax + AN_FIRST]
aml_nslc_loop:
	cmp	eax, AML_NODE_NONE
	je	aml_nslc_done
	sub	r10d, 1
	jc	aml_error_invalid_node        ; boucle/corruption
	mov	r9d, eax
	call	aml_ns_node_addr
	cmp	[rax + AN_NAME], r8d
	je	aml_nslc_found
	mov	eax, [rax + AN_NEXT]
	jmp	aml_nslc_loop
aml_nslc_found:
	mov	eax, r9d
aml_nslc_done:
	ret

; ecx = parent, rsi = ptr nom, edx = type si creation -> eax = index
aml_ns_find_or_create:
	push	rcx
	push	rdx
	push	rsi
	call	aml_ns_lookup_child
	pop	rsi
	pop	rdx
	pop	rcx
	cmp	eax, AML_NODE_NONE
	jne	aml_nsfc_ret
	mov	r8d, ecx
	mov	ecx, edx
	call	aml_namespace_alloc_node
	mov	r9d, eax
	mov	ecx, r8d
	mov	edx, eax
	call	aml_namespace_attach_child
	mov	eax, r9d
aml_nsfc_ret:
	ret

; -> eax = node de depart selon aml_path_root / aml_path_up / aml_current_node
aml_ns_resolve_start:
	cmp	byte [aml_path_root], 0
	je	aml_nsrs_rel
	xor	eax, eax                      ; "\" => root
	ret
aml_nsrs_rel:
	mov	eax, [aml_current_node]
	mov	ecx, [aml_path_up]
aml_nsrs_up:
	test	ecx, ecx
	jz	aml_nsrs_done
	test	eax, eax
	jz	aml_error_invalid_node        ; ^ au-dessus de root
	push	rcx
	call	aml_ns_node_addr
	pop	rcx
	mov	eax, [rax + AN_PARENT]
	dec	ecx
	jmp	aml_nsrs_up
aml_nsrs_done:
	ret

; ecx = N : descend les N premiers segments du chemin courant
; (find-or-create de type SCOPE) -> eax = node
aml_ns_walk:
	mov	[aml_walk_n], ecx
	mov	dword [aml_walk_i], 0
	call	aml_ns_resolve_start
	mov	[aml_walk_node], eax
aml_nsw_loop:
	mov	eax, [aml_walk_i]
	cmp	eax, [aml_walk_n]
	jae	aml_nsw_done
	lea	rsi, [aml_path_segs]
	lea	rsi, [rsi + rax*4]
	mov	ecx, [aml_walk_node]
	mov	edx, AML_NODE_SCOPE
	call	aml_ns_find_or_create
	mov	[aml_walk_node], eax
	inc	dword [aml_walk_i]
	jmp	aml_nsw_loop
aml_nsw_done:
	mov	eax, [aml_walk_node]
	ret

; ecx = type : cree un node DEFINI par le chemin courant -> eax = index
aml_ns_define:
	push	rcx
	mov	ecx, [aml_path_count]
	test	ecx, ecx
	jz	aml_error_bad_name            ; NullName ne peut pas definir un objet
	dec	ecx
	call	aml_ns_walk
	mov	[aml_def_parent], eax
	mov	eax, [aml_path_count]
	dec	eax
	lea	rsi, [aml_path_segs]
	lea	rsi, [rsi + rax*4]

	; ---- NEW : si un Scope() anterieur a deja cree ce nom (placeholder
	;      de type SCOPE), on le promeut au vrai type au lieu de dupliquer ----
	pop	rcx                           ; ecx = type demande
	push	rcx
	push	rsi
	mov	ecx, [aml_def_parent]
	call	aml_ns_lookup_child           ; rsi = nom -> eax = idx ou NONE
	pop	rsi
	pop	rdx                           ; edx = type demande
	mov	r8d, edx
	cmp	eax, AML_NODE_NONE
	je	aml_nsdf_new
	cmp	r8d, AML_NODE_SCOPE
	je	aml_nsdf_new
	mov	r9d, eax
	call	aml_ns_node_addr              ; rax = adresse (clobber rdx)
	cmp	byte [rax + AN_TYPE], AML_NODE_SCOPE
	jne	aml_nsdf_new
	mov	[rax + AN_TYPE], r8b          ; promotion
	mov	eax, r9d
	mov	[aml_def_idx], eax
	ret
aml_nsdf_new:
	mov	ecx, r8d
	; ---- fin NEW ----
	call	aml_namespace_alloc_node
	mov	[aml_def_idx], eax
	mov	ecx, [aml_def_parent]
	mov	edx, eax
	call	aml_namespace_attach_child
	mov	eax, [aml_def_idx]
	ret

; ecx = type -> eax = ecx = index (+ ligne NODE:)
aml_ns_define_log:
	call	aml_ns_define
	mov	ecx, eax
	call	aml_ns_debug_node
	mov	eax, ecx
	ret

; ecx = type : node anonyme (Buffer/Package orphelins) sous le scope courant
aml_ns_define_anon_log:
	xor	esi, esi
	call	aml_namespace_alloc_node
	mov	[aml_def_idx], eax
	mov	ecx, [aml_current_node]
	mov	edx, eax
	call	aml_namespace_attach_child
	mov	ecx, [aml_def_idx]
	call	aml_ns_debug_node
	ret

; ---------------- pile de scopes (distincte de aml_pkg_stack) ---------
aml_scope_push:                       ; empile aml_current_node
	mov	edx, [aml_scope_depth]
	cmp	edx, AML_SCOPE_MAX
	jae	aml_error_scope_ovf
	lea	r10, [aml_scope_stack]
	mov	eax, [aml_current_node]
	mov	[r10 + rdx*4], eax
	inc	edx
	mov	[aml_scope_depth], edx
	ret

aml_scope_pop:                        ; current = depile
	mov	edx, [aml_scope_depth]
	test	edx, edx
	jz	aml_error_scope_unf
	dec	edx
	mov	[aml_scope_depth], edx
	lea	r10, [aml_scope_stack]
	mov	eax, [r10 + rdx*4]
	cmp	eax, [aml_node_count]
	jae	aml_error_invalid_node
	mov	[aml_current_node], eax
	ret

aml_scope_enter_node:                 ; ecx = node : push current; current = ecx
	cmp	ecx, [aml_node_count]
	jae	aml_error_invalid_node
	call	aml_scope_push
	mov	[aml_current_node], ecx
	ret

; ---------------- init ------------------------------------------------
aml_namespace_init:
	mov	dword [aml_node_count], 0
	mov	dword [aml_scope_depth], 0
	mov	dword [aml_current_node], 0
	mov	dword [aml_path_count], 0
	mov	dword [aml_path_up], 0
	mov	byte [aml_path_root], 0
	mov	ecx, AML_NODE_ROOT
	lea	rsi, [aml_root_name]
	call	aml_namespace_alloc_node
	test	eax, eax
	jnz	aml_error_invalid_node        ; root DOIT etre l'index 0
	mov	[aml_current_node], eax
	mov	ecx, eax
	call	aml_ns_debug_node
	ret
