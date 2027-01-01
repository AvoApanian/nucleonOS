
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
ec_msg_build:    U16 "EC BUILD 20261231-G (EC PORT TEST STAGES, SPLIT) NODES="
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
ec_msg_read_off: U16 "EC PORT TEST DISABLED (EC_TEST_STAGE 0 in ec_main.asm)"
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

ec_msg_pt_hdr:   U16 "EC PORT TEST (READ-ONLY, BOUNDED TIMEOUTS) STAGE="
	dw 0
ec_msg_st1:      U16 "  STAGE 1 - STATUS PORT, IN ONLY, 3 SAMPLES:"
	dw 0
ec_msg_sp2:      U16 " "
	dw 0
ec_msg_stflags:  U16 "  STATUS FLAGS:"
	dw 0
ec_msg_none:     U16 " NONE"
	dw 0
ec_msg_f_obf:    U16 " OBF"
	dw 0
ec_msg_f_ibf:    U16 " IBF"
	dw 0
ec_msg_f_cmd:    U16 " CMD"
	dw 0
ec_msg_f_burst:  U16 " BURST"
	dw 0
ec_msg_f_sci:    U16 " SCI"
	dw 0
ec_msg_f_smi:    U16 " SMI"
	dw 0
ec_msg_st2:      U16 "  STAGE 2 - ONE BYTE: CMD 0x80 (RD_EC), OFFSET 0x00:"
	dw 13,10,0
ec_msg_st2_ok:   U16 "  EC[0x00] = "
	dw 0
ec_msg_st2_fail: U16 "  EC READ FAILED, CODE="
	dw 0
ec_msg_fc1:      U16 " STALE OUTPUT (OBF) SET BEFORE START, NOT CONSUMED"
	dw 13,10,0
ec_msg_fc2:      U16 " IBF STUCK BEFORE COMMAND (TIMEOUT)"
	dw 13,10,0
ec_msg_fc3:      U16 " IBF STUCK AFTER COMMAND 0x80 (TIMEOUT)"
	dw 13,10,0
ec_msg_fc4:      U16 " OBF TIMEOUT AFTER ADDRESS (NO DATA)"
	dw 13,10,0
ec_msg_st_after: U16 "  STATUS AFTER: "
	dw 0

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
ec_status:       resb 1
ec_fail_code:    resb 1
