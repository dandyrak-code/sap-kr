*&---------------------------------------------------------------------*
*& Include          ZRIF18_MAP_COA_F01
*&---------------------------------------------------------------------*

*&---------------------------------------------------------------------*
*& Form F_F4_FILE
*&---------------------------------------------------------------------*
FORM f_f4_file.

  DATA: lt_file TYPE filetable,
        lv_rc   TYPE i.

  cl_gui_frontend_services=>file_open_dialog(
    EXPORTING
      window_title = '매핑 엑셀 파일 선택'
      file_filter  = 'Excel (*.xlsx)|*.xlsx'
    CHANGING
      file_table   = lt_file
      rc           = lv_rc
    EXCEPTIONS
      OTHERS       = 1 ).
  IF sy-subrc = 0 AND lv_rc > 0.
    p_file = lt_file[ 1 ]-filename.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_READ_EXCEL
*&---------------------------------------------------------------------*
FORM f_read_excel.

  DATA: lt_bin   TYPE solix_tab,
        lv_len   TYPE i,
        lv_xstr  TYPE xstring,
        lo_xl    TYPE REF TO cl_fdt_xl_spreadsheet,
        lt_names TYPE if_fdt_doc_spreadsheet=>t_worksheet_names,
        lv_sheet TYPE string,
        lr_data  TYPE REF TO data,
        lt_fld   TYPE STANDARD TABLE OF string WITH EMPTY KEY,
        lt_pos   TYPE STANDARD TABLE OF i WITH EMPTY KEY,
        lt_hpos  TYPE STANDARD TABLE OF i WITH EMPTY KEY,
        lv_found TYPE abap_bool,
        lv_hdr   TYPE string,
        lv_col   TYPE i,
        lv_idx   TYPE i,
        lv_rowno TYPE i,
        lv_ok    TYPE abap_bool,
        lv_msg   TYPE string,
        ls_raw   TYPE ty_tmpl,
        ls_row   TYPE ty_row.

  FIELD-SYMBOLS: <lt_xl>   TYPE STANDARD TABLE,
                 <ls_xl>   TYPE any,
                 <lv_cell> TYPE any,
                 <lv_dst>  TYPE any.

  IF p_file IS INITIAL.
    MESSAGE '엑셀 파일을 지정하세요.' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  cl_gui_frontend_services=>gui_upload(
    EXPORTING
      filename   = CONV string( p_file )
      filetype   = 'BIN'
    IMPORTING
      filelength = lv_len
    CHANGING
      data_tab   = lt_bin
    EXCEPTIONS
      OTHERS     = 1 ).
  IF sy-subrc <> 0.
    MESSAGE '파일을 읽을 수 없습니다. 경로와 파일이 열려 있는지 확인하세요.' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  lv_xstr = cl_bcs_convert=>solix_to_xstring( it_solix = lt_bin
                                               iv_size  = lv_len ).

  TRY.
      lo_xl = NEW cl_fdt_xl_spreadsheet( document_name = CONV string( p_file )
                                         xdocument     = lv_xstr ).
    CATCH cx_fdt_excel_core INTO DATA(lx_xl).
      lv_msg = lx_xl->get_text( ).
      MESSAGE lv_msg TYPE 'S' DISPLAY LIKE 'E'.
      LEAVE LIST-PROCESSING.
  ENDTRY.

  lo_xl->if_fdt_doc_spreadsheet~get_worksheet_names( IMPORTING worksheet_names = lt_names ).
  IF p_sheet IS INITIAL.
    READ TABLE lt_names INTO lv_sheet INDEX 1.
  ELSE.
    lv_sheet = p_sheet.
    READ TABLE lt_names TRANSPORTING NO FIELDS WITH KEY table_line = lv_sheet.
  ENDIF.
  IF sy-subrc <> 0 OR lv_sheet IS INITIAL.
    MESSAGE '지정한 시트를 찾을 수 없습니다.' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  lr_data = lo_xl->if_fdt_doc_spreadsheet~get_itab_from_worksheet( lv_sheet ).
  ASSIGN lr_data->* TO <lt_xl>.

  " 1행 머리글이 필드명이면 머리글 기준으로, 아니면 A~G 열 순서대로 읽음
  lt_fld  = VALUE #( ( `KTOPL` ) ( `BUKRS` ) ( `SAKNR_OLD` ) ( `SAKNR_NEW` )
                     ( `IFRS18_CAT` ) ( `DATAB` ) ( `REMARK` ) ).
  lt_pos  = VALUE #( ( 1 ) ( 2 ) ( 3 ) ( 4 ) ( 5 ) ( 6 ) ( 7 ) ).
  lt_hpos = VALUE #( ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 0 ) ( 0 ) ).
  READ TABLE <lt_xl> ASSIGNING <ls_xl> INDEX 1.
  IF sy-subrc = 0.
    DO.
      lv_col = sy-index.
      ASSIGN COMPONENT lv_col OF STRUCTURE <ls_xl> TO <lv_cell>.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      lv_hdr = to_upper( condense( CONV string( <lv_cell> ) ) ).
      READ TABLE lt_fld TRANSPORTING NO FIELDS WITH KEY table_line = lv_hdr.
      IF sy-subrc = 0.
        lv_idx = sy-tabix.
        lt_hpos[ lv_idx ] = lv_col.
        lv_found = abap_true.
      ENDIF.
    ENDDO.
  ENDIF.
  IF lv_found = abap_true.
    lt_pos = lt_hpos.
  ENDIF.

  LOOP AT <lt_xl> ASSIGNING <ls_xl> FROM 2.
    lv_rowno = sy-tabix.

    CLEAR ls_raw.
    LOOP AT lt_pos INTO lv_col.
      lv_idx = sy-tabix.
      CHECK lv_col > 0.
      ASSIGN COMPONENT lv_col OF STRUCTURE <ls_xl> TO <lv_cell>.
      CHECK sy-subrc = 0.
      ASSIGN COMPONENT lv_idx OF STRUCTURE ls_raw TO <lv_dst>.
      <lv_dst> = condense( CONV string( <lv_cell> ) ).
    ENDLOOP.
    IF ls_raw IS INITIAL.
      CONTINUE.                                   " 빈 행
    ENDIF.

    CLEAR ls_row.
    ls_row-rowno      = lv_rowno.
    ls_row-status     = c_status_ok.
    ls_row-ktopl      = to_upper( ls_raw-ktopl ).
    ls_row-bukrs      = to_upper( ls_raw-bukrs ).
    ls_row-ifrs18_cat = to_upper( ls_raw-ifrs18_cat ).
    ls_row-remark     = ls_raw-remark.

    IF strlen( ls_raw-ktopl ) > 4.
      PERFORM f_add_msg USING c_status_err '계정과목표 4자리 초과' CHANGING ls_row.
    ENDIF.
    IF strlen( ls_raw-bukrs ) > 4.
      PERFORM f_add_msg USING c_status_err '회사코드 4자리 초과' CHANGING ls_row.
    ENDIF.
    IF strlen( ls_raw-ifrs18_cat ) > 12.
      PERFORM f_add_msg USING c_status_err 'IFRS18 분류 12자리 초과' CHANGING ls_row.
    ENDIF.
    IF strlen( ls_raw-remark ) > 100.
      PERFORM f_add_msg USING c_status_warn '비고 100자 초과분 잘림' CHANGING ls_row.
    ENDIF.

    PERFORM f_conv_acct USING ls_raw-saknr_old CHANGING ls_row-saknr_old lv_ok.
    IF lv_ok = abap_false.
      PERFORM f_add_msg USING c_status_err '구계정 10자리 초과' CHANGING ls_row.
    ENDIF.
    PERFORM f_conv_acct USING ls_raw-saknr_new CHANGING ls_row-saknr_new lv_ok.
    IF lv_ok = abap_false.
      PERFORM f_add_msg USING c_status_err '신계정 10자리 초과' CHANGING ls_row.
    ENDIF.

    PERFORM f_parse_date USING ls_raw-datab CHANGING ls_row-datab lv_ok.
    IF lv_ok = abap_false.
      lv_msg = |적용일 형식 오류({ ls_raw-datab })|.
      PERFORM f_add_msg USING c_status_err lv_msg CHANGING ls_row.
    ENDIF.

    APPEND ls_row TO gt_row.
  ENDLOOP.

  IF gt_row IS INITIAL.
    MESSAGE '엑셀에 데이터 행이 없습니다(1행은 머리글).' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_CONV_ACCT - 계정번호 대문자 + 앞자리 0 채움
*&---------------------------------------------------------------------*
FORM f_conv_acct USING    iv_raw   TYPE string
                 CHANGING cv_saknr TYPE saknr
                          cv_ok    TYPE abap_bool.

  DATA: lv_raw TYPE string,
        lv_in  TYPE saknr.

  CLEAR cv_saknr.
  cv_ok = abap_true.

  lv_raw = to_upper( condense( iv_raw ) ).
  IF lv_raw IS INITIAL.
    RETURN.
  ENDIF.
  IF strlen( lv_raw ) > 10.
    cv_ok = abap_false.
    RETURN.
  ENDIF.

  lv_in = lv_raw.
  CALL FUNCTION 'CONVERSION_EXIT_ALPHA_INPUT'
    EXPORTING
      input  = lv_in
    IMPORTING
      output = cv_saknr.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_PARSE_DATE
*&   YYYYMMDD / YYYY-MM-DD / YYYY.MM.DD / YYYY/MM/DD / 엑셀 날짜 일련번호
*&---------------------------------------------------------------------*
FORM f_parse_date USING    iv_raw  TYPE string
                  CHANGING cv_date TYPE dats
                           cv_ok   TYPE abap_bool.

  DATA: lt_part TYPE STANDARD TABLE OF string WITH EMPTY KEY,
        lv_str  TYPE string,
        lv_int  TYPE string,
        lv_num  TYPE i.

  CLEAR cv_date.
  cv_ok = abap_true.

  lv_str = condense( iv_raw ).
  IF lv_str IS INITIAL.
    RETURN.
  ENDIF.

  SPLIT lv_str AT '.' INTO TABLE lt_part.
  READ TABLE lt_part INTO lv_int INDEX 1.
  IF lines( lt_part ) <= 2 AND lv_int IS NOT INITIAL
     AND lv_int CO '0123456789' AND strlen( lv_int ) <= 5.
    " 날짜 서식 셀은 일련번호로 저장됨(1900 날짜 체계, 1 = 1900-01-01)
    lv_num  = lv_int.
    cv_date = '18991230'.
    cv_date = cv_date + lv_num.
  ELSE.
    TRANSLATE lv_str USING '- . / '.
    CONDENSE lv_str NO-GAPS.
    IF strlen( lv_str ) <> 8 OR lv_str CN '0123456789'.
      cv_ok = abap_false.
      RETURN.
    ENDIF.
    cv_date = lv_str.
  ENDIF.

  CALL FUNCTION 'DATE_CHECK_PLAUSIBILITY'
    EXPORTING
      date   = cv_date
    EXCEPTIONS
      OTHERS = 1.
  IF sy-subrc <> 0.
    CLEAR cv_date.
    cv_ok = abap_false.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_ADD_MSG - 상태는 ERROR > WARN > OK 순으로 유지, 메시지는 누적
*&---------------------------------------------------------------------*
FORM f_add_msg USING    iv_status TYPE char5
                        iv_text   TYPE clike
               CHANGING cs_row    TYPE ty_row.

  CASE iv_status.
    WHEN c_status_err.
      cs_row-status = c_status_err.
    WHEN c_status_warn.
      IF cs_row-status <> c_status_err.
        cs_row-status = c_status_warn.
      ENDIF.
  ENDCASE.

  IF cs_row-message IS INITIAL.
    cs_row-message = iv_text.
  ELSE.
    cs_row-message = |{ cs_row-message }; { iv_text }|.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_VALIDATE
*&---------------------------------------------------------------------*
FORM f_validate.

  TYPES: BEGIN OF ty_acct,
           ktopl TYPE ktopl,
           saknr TYPE saknr,
         END OF ty_acct,
         BEGIN OF ty_t001,
           bukrs TYPE bukrs,
           ktopl TYPE ktopl,
         END OF ty_t001.

  DATA: lt_t004 TYPE SORTED TABLE OF ktopl WITH UNIQUE KEY table_line,
        lt_t001 TYPE HASHED TABLE OF ty_t001 WITH UNIQUE KEY bukrs,
        lt_acct TYPE SORTED TABLE OF ty_acct WITH UNIQUE KEY ktopl saknr,
        lt_ska1 TYPE SORTED TABLE OF ty_acct WITH UNIQUE KEY ktopl saknr,
        lt_skat TYPE SORTED TABLE OF skat WITH UNIQUE KEY spras ktopl saknr,
        lt_db   TYPE SORTED TABLE OF ztif18_map WITH UNIQUE KEY ktopl bukrs saknr_old saknr_new,
        lt_key  TYPE SORTED TABLE OF ty_key WITH UNIQUE KEY ktopl bukrs saknr_old saknr_new,
        lt_kt   TYPE RANGE OF ktopl,
        ls_key  TYPE ty_key,
        ls_t001 TYPE ty_t001,
        ls_db   TYPE ztif18_map,
        ls_row  TYPE ty_row,
        lv_msg  TYPE string.

  SELECT ktopl FROM t004 INTO TABLE @lt_t004.
  SELECT bukrs, ktopl FROM t001 INTO TABLE @lt_t001.
  SELECT * FROM ztif18_map INTO TABLE @lt_db.

  " 파일 내 중복 키
  LOOP AT gt_row ASSIGNING FIELD-SYMBOL(<ls_row>).
    ls_key = CORRESPONDING #( <ls_row> ).
    INSERT ls_key INTO TABLE lt_key.
    IF sy-subrc <> 0.
      READ TABLE lt_key INTO DATA(ls_dup)
           WITH TABLE KEY ktopl     = ls_key-ktopl
                          bukrs     = ls_key-bukrs
                          saknr_old = ls_key-saknr_old
                          saknr_new = ls_key-saknr_new.
      lv_msg = |파일 내 중복 키(행 { ls_dup-rowno }과 동일)|.
      PERFORM f_add_msg USING c_status_err lv_msg CHANGING <ls_row>.
    ENDIF.
    IF <ls_row>-ktopl IS NOT INITIAL AND NOT line_exists( lt_kt[ low = <ls_row>-ktopl ] ).
      APPEND VALUE #( sign = 'I' option = 'EQ' low = <ls_row>-ktopl ) TO lt_kt.
    ENDIF.
  ENDLOOP.

  " 전체 교체: 파일의 계정과목표에 속하지만 파일에 없는 DB 행은 삭제 대상
  IF p_repl = abap_true AND lt_kt IS NOT INITIAL.
    LOOP AT lt_db INTO ls_db WHERE ktopl IN lt_kt.
      CHECK NOT line_exists( lt_key[ ktopl     = ls_db-ktopl
                                     bukrs     = ls_db-bukrs
                                     saknr_old = ls_db-saknr_old
                                     saknr_new = ls_db-saknr_new ] ).
      CLEAR ls_row.
      ls_row = CORRESPONDING #( ls_db ).
      ls_row-rowno   = 0.
      ls_row-action  = 'DELETE'.
      ls_row-status  = c_status_warn.
      ls_row-message = '파일에 없음 - 반영 시 삭제됨'.
      APPEND ls_row TO gt_row.
    ENDLOOP.
  ENDIF.

  " 계정 마스터 / 텍스트
  LOOP AT gt_row ASSIGNING <ls_row>.
    INSERT VALUE #( ktopl = <ls_row>-ktopl saknr = <ls_row>-saknr_old ) INTO TABLE lt_acct.
    INSERT VALUE #( ktopl = <ls_row>-ktopl saknr = <ls_row>-saknr_new ) INTO TABLE lt_acct.
  ENDLOOP.
  IF lt_acct IS NOT INITIAL.
    SELECT ktopl, saknr FROM ska1
      FOR ALL ENTRIES IN @lt_acct
      WHERE ktopl = @lt_acct-ktopl
        AND saknr = @lt_acct-saknr
      INTO TABLE @lt_ska1.
    SELECT * FROM skat
      FOR ALL ENTRIES IN @lt_acct
      WHERE spras IN ( @sy-langu, 'E' )
        AND ktopl = @lt_acct-ktopl
        AND saknr = @lt_acct-saknr
      INTO TABLE @lt_skat.
  ENDIF.

  LOOP AT gt_row ASSIGNING <ls_row>.

    <ls_row>-old_txt = VALUE #( lt_skat[ spras = sy-langu ktopl = <ls_row>-ktopl saknr = <ls_row>-saknr_old ]-txt20
                         DEFAULT VALUE #( lt_skat[ spras = 'E' ktopl = <ls_row>-ktopl saknr = <ls_row>-saknr_old ]-txt20 OPTIONAL ) ).
    <ls_row>-new_txt = VALUE #( lt_skat[ spras = sy-langu ktopl = <ls_row>-ktopl saknr = <ls_row>-saknr_new ]-txt20
                         DEFAULT VALUE #( lt_skat[ spras = 'E' ktopl = <ls_row>-ktopl saknr = <ls_row>-saknr_new ]-txt20 OPTIONAL ) ).

    CHECK <ls_row>-rowno > 0.                     " 삭제 대상 행은 점검 제외

    " 계정과목표
    IF <ls_row>-ktopl IS INITIAL.
      PERFORM f_add_msg USING c_status_err '계정과목표 누락' CHANGING <ls_row>.
    ELSEIF NOT line_exists( lt_t004[ table_line = <ls_row>-ktopl ] ).
      PERFORM f_add_msg USING c_status_err '계정과목표가 T004에 없음' CHANGING <ls_row>.
    ENDIF.

    " 회사코드(공란 = 계정과목표 전체)
    IF <ls_row>-bukrs IS NOT INITIAL.
      READ TABLE lt_t001 INTO ls_t001 WITH TABLE KEY bukrs = <ls_row>-bukrs.
      IF sy-subrc <> 0.
        PERFORM f_add_msg USING c_status_err '회사코드가 T001에 없음' CHANGING <ls_row>.
      ELSEIF ls_t001-ktopl <> <ls_row>-ktopl.
        lv_msg = |회사코드 { <ls_row>-bukrs }의 계정과목표는 { ls_t001-ktopl }|.
        PERFORM f_add_msg USING c_status_err lv_msg CHANGING <ls_row>.
      ENDIF.
    ENDIF.

    " 구계정: 반드시 존재
    IF <ls_row>-saknr_old IS INITIAL.
      PERFORM f_add_msg USING c_status_err '구계정 누락' CHANGING <ls_row>.
    ELSEIF NOT line_exists( lt_ska1[ ktopl = <ls_row>-ktopl saknr = <ls_row>-saknr_old ] ).
      PERFORM f_add_msg USING c_status_err '구계정이 계정과목표에 없음(SKA1)' CHANGING <ls_row>.
    ENDIF.

    " 신계정: 아직 생성 전일 수 있으므로 경고
    IF <ls_row>-saknr_new IS INITIAL.
      PERFORM f_add_msg USING c_status_err '신계정 누락' CHANGING <ls_row>.
    ELSEIF NOT line_exists( lt_ska1[ ktopl = <ls_row>-ktopl saknr = <ls_row>-saknr_new ] ).
      PERFORM f_add_msg USING c_status_warn '신계정 미생성(SKA1 없음)' CHANGING <ls_row>.
    ENDIF.

    IF <ls_row>-saknr_old IS NOT INITIAL AND <ls_row>-saknr_old = <ls_row>-saknr_new.
      PERFORM f_add_msg USING c_status_warn '구계정과 신계정이 같음' CHANGING <ls_row>.
    ENDIF.

    " IFRS18 분류
    IF <ls_row>-ifrs18_cat IS INITIAL.
      PERFORM f_add_msg USING c_status_warn 'IFRS18 분류 미입력' CHANGING <ls_row>.
    ELSE.
      CASE <ls_row>-ifrs18_cat.
        WHEN 'OPERATING' OR 'INVESTING' OR 'FINANCING' OR 'INCOME_TAX' OR 'DISCONTINUED'.
        WHEN OTHERS.
          PERFORM f_add_msg USING c_status_err
                  'IFRS18 분류 오류(OPERATING/INVESTING/FINANCING/INCOME_TAX/DISCONTINUED)'
                  CHANGING <ls_row>.
      ENDCASE.
    ENDIF.

    " DB 대비 처리구분
    READ TABLE lt_db INTO ls_db
         WITH TABLE KEY ktopl     = <ls_row>-ktopl
                        bukrs     = <ls_row>-bukrs
                        saknr_old = <ls_row>-saknr_old
                        saknr_new = <ls_row>-saknr_new.
    IF sy-subrc <> 0.
      <ls_row>-action = 'NEW'.
    ELSEIF ls_db-ifrs18_cat = <ls_row>-ifrs18_cat
       AND ls_db-datab      = <ls_row>-datab
       AND ls_db-remark     = <ls_row>-remark.
      <ls_row>-action = 'SAME'.
    ELSE.
      <ls_row>-action = 'CHANGE'.
    ENDIF.

  ENDLOOP.

  LOOP AT gt_row ASSIGNING <ls_row>.
    <ls_row>-light = SWITCH #( <ls_row>-status WHEN c_status_err  THEN '1'
                                               WHEN c_status_warn THEN '2'
                                               ELSE '3' ).
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_UPDATE - 오류가 한 건도 없을 때만 전체 반영
*&---------------------------------------------------------------------*
FORM f_update.

  DATA: lt_ins TYPE STANDARD TABLE OF ztif18_map WITH EMPTY KEY,
        lt_kt  TYPE RANGE OF ktopl,
        lv_cnt TYPE i,
        lv_del TYPE i.

  IF line_exists( gt_row[ status = c_status_err ] ).
    gv_result = '오류 행이 있어 DB에 반영하지 않음'.
    MESSAGE '오류 행이 있어 DB에 반영하지 않았습니다. 수정 후 다시 실행하세요.' TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  LOOP AT gt_row INTO DATA(ls_row) WHERE rowno > 0.
    APPEND CORRESPONDING ztif18_map( ls_row ) TO lt_ins.
    IF NOT line_exists( lt_kt[ low = ls_row-ktopl ] ).
      APPEND VALUE #( sign = 'I' option = 'EQ' low = ls_row-ktopl ) TO lt_kt.
    ENDIF.
  ENDLOOP.
  IF lt_ins IS INITIAL OR lt_kt IS INITIAL.
    MESSAGE '반영할 행이 없습니다.' TYPE 'S' DISPLAY LIKE 'W'.
    RETURN.
  ENDIF.

  CALL FUNCTION 'VIEW_AUTHORITY_CHECK'
    EXPORTING
      view_action = 'U'
      view_name   = c_tabname
    EXCEPTIONS
      OTHERS      = 1.
  IF sy-subrc <> 0.
    gv_result = '변경 권한 없음 - 반영하지 않음'.
    MESSAGE 'ZTIF18_MAP 변경 권한이 없습니다(S_TABU_DIS / S_TABU_NAM).' TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  CALL FUNCTION 'ENQUEUE_E_TABLE'
    EXPORTING
      mode_rstable   = 'E'
      tabname        = c_tabname
    EXCEPTIONS
      foreign_lock   = 1
      system_failure = 2
      OTHERS         = 3.
  IF sy-subrc <> 0.
    gv_result = '테이블 잠김 - 반영하지 않음'.
    MESSAGE |ZTIF18_MAP을 다른 사용자({ sy-msgv1 })가 사용 중입니다.| TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  IF p_repl = abap_true.
    DELETE FROM ztif18_map WHERE ktopl IN @lt_kt.
    lv_del = sy-dbcnt.
    INSERT ztif18_map FROM TABLE @lt_ins ACCEPTING DUPLICATE KEYS.
  ELSE.
    MODIFY ztif18_map FROM TABLE @lt_ins.
  ENDIF.
  lv_cnt = sy-dbcnt.

  IF sy-subrc = 0.
    COMMIT WORK AND WAIT.
    gv_result = |DB 반영 완료: 저장 { lv_cnt }건, 삭제 { lv_del }건|.
    MESSAGE gv_result TYPE 'S'.
  ELSE.
    ROLLBACK WORK.
    gv_result = 'DB 반영 실패 - 롤백'.
    MESSAGE 'DB 반영 중 오류가 발생하여 롤백했습니다.' TYPE 'S' DISPLAY LIKE 'E'.
  ENDIF.

  CALL FUNCTION 'DEQUEUE_E_TABLE'
    EXPORTING
      mode_rstable = 'E'
      tabname      = c_tabname.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_DISPLAY
*&---------------------------------------------------------------------*
FORM f_display.

  DATA: lo_alv  TYPE REF TO cl_salv_table,
        lo_cols TYPE REF TO cl_salv_columns_table,
        lv_head TYPE lvc_title.

  IF gt_row IS INITIAL.
    RETURN.
  ENDIF.

  TRY.
      cl_salv_table=>factory( IMPORTING r_salv_table = lo_alv
                              CHANGING  t_table      = gt_row ).
    CATCH cx_salv_msg INTO DATA(lx_msg).
      MESSAGE lx_msg TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
  ENDTRY.

  DATA(lv_all) = lines( gt_row ).
  DATA(lv_err) = REDUCE i( INIT ne = 0 FOR le IN gt_row WHERE ( status = c_status_err )  NEXT ne = ne + 1 ).
  DATA(lv_wrn) = REDUCE i( INIT nw = 0 FOR lw IN gt_row WHERE ( status = c_status_warn ) NEXT nw = nw + 1 ).

  IF gv_result IS INITIAL.
    gv_result = COND #( WHEN p_test = abap_true THEN '검증만 실행(DB 반영 안 함)' ).
  ENDIF.
  lv_head = |ZTIF18_MAP 업로드 - 전체 { lv_all } / 오류 { lv_err } / 경고 { lv_wrn } - { gv_result }|.

  lo_alv->get_functions( )->set_all( abap_true ).
  lo_alv->get_display_settings( )->set_striped_pattern( abap_true ).
  lo_alv->get_display_settings( )->set_list_header( lv_head ).

  lo_cols = lo_alv->get_columns( ).
  lo_cols->set_optimize( abap_true ).
  TRY.
      lo_cols->set_exception_column( 'LIGHT' ).
    CATCH cx_salv_data_error.
  ENDTRY.

  PERFORM f_col USING lo_cols:
          'ROWNO'      '엑셀행',
          'ACTION'     '처리구분',
          'KTOPL'      '계정과목표',
          'BUKRS'      '회사코드',
          'SAKNR_OLD'  '구계정',
          'OLD_TXT'    '구계정명',
          'SAKNR_NEW'  '신계정',
          'NEW_TXT'    '신계정명',
          'IFRS18_CAT' 'IFRS18분류',
          'DATAB'      '적용일',
          'REMARK'     '비고',
          'STATUS'     '상태',
          'MESSAGE'    '메시지'.

  lo_alv->display( ).

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_COL
*&---------------------------------------------------------------------*
FORM f_col USING io_cols TYPE REF TO cl_salv_columns_table
                 iv_name TYPE clike
                 iv_text TYPE clike.

  TRY.
      DATA(lo_col) = io_cols->get_column( CONV lvc_fname( iv_name ) ).
      lo_col->set_short_text( CONV scrtext_s( iv_text ) ).
      lo_col->set_medium_text( CONV scrtext_m( iv_text ) ).
      lo_col->set_long_text( CONV scrtext_l( iv_text ) ).
    CATCH cx_salv_not_found.
  ENDTRY.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_DOWNLOAD_TEMPLATE - 현재 DB 내용(없으면 예시 1행)을 xlsx로 저장
*&---------------------------------------------------------------------*
FORM f_download_template.

  DATA: lt_tmpl TYPE STANDARD TABLE OF ty_tmpl WITH EMPTY KEY,
        lt_bin  TYPE solix_tab,
        lv_xstr TYPE xstring,
        lv_len  TYPE i,
        lv_name TYPE string,
        lv_path TYPE string,
        lv_full TYPE string,
        lv_act  TYPE i.

  SELECT * FROM ztif18_map INTO TABLE @DATA(lt_map) ORDER BY PRIMARY KEY.

  LOOP AT lt_map INTO DATA(ls_map).
    APPEND VALUE #( ktopl      = ls_map-ktopl
                    bukrs      = ls_map-bukrs
                    saknr_old  = |{ ls_map-saknr_old ALPHA = OUT }|
                    saknr_new  = |{ ls_map-saknr_new ALPHA = OUT }|
                    ifrs18_cat = ls_map-ifrs18_cat
                    datab      = COND #( WHEN ls_map-datab IS NOT INITIAL THEN |{ ls_map-datab }| )
                    remark     = ls_map-remark ) TO lt_tmpl.
  ENDLOOP.
  IF lt_tmpl IS INITIAL.
    lt_tmpl = VALUE #( ( ktopl = 'KCOA' bukrs = '' saknr_old = '41010503' saknr_new = '41010505'
                         ifrs18_cat = 'OPERATING' datab = '20270101' remark = '예시 행 - 삭제 후 입력' ) ).
  ENDIF.

  TRY.
      lv_xstr = cl_fdt_xl_spreadsheet=>if_fdt_doc_spreadsheet~create_document(
                  name         = 'ZTIF18_MAP.xlsx'
                  itab         = REF #( lt_tmpl )
                  iv_call_type = if_fdt_doc_spreadsheet=>gc_call_dec_table ).
    CATCH cx_fdt_excel_core INTO DATA(lx_xl).
      DATA(lv_msg) = lx_xl->get_text( ).
      MESSAGE lv_msg TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
  ENDTRY.

  cl_gui_frontend_services=>file_save_dialog(
    EXPORTING
      default_file_name = 'ZTIF18_MAP.xlsx'
      default_extension = 'xlsx'
      file_filter       = 'Excel (*.xlsx)|*.xlsx'
    CHANGING
      filename          = lv_name
      path              = lv_path
      fullpath          = lv_full
      user_action       = lv_act
    EXCEPTIONS
      OTHERS            = 1 ).
  IF sy-subrc <> 0 OR lv_act <> cl_gui_frontend_services=>action_ok.
    RETURN.
  ENDIF.

  lt_bin = cl_bcs_convert=>xstring_to_solix( iv_xstring = lv_xstr ).
  lv_len = xstrlen( lv_xstr ).

  cl_gui_frontend_services=>gui_download(
    EXPORTING
      bin_filesize = lv_len
      filename     = lv_full
      filetype     = 'BIN'
    CHANGING
      data_tab     = lt_bin
    EXCEPTIONS
      OTHERS       = 1 ).
  IF sy-subrc = 0.
    MESSAGE |템플릿 저장 완료: { lv_full } ({ lines( lt_tmpl ) }행)| TYPE 'S'.
  ELSE.
    MESSAGE '템플릿 저장에 실패했습니다.' TYPE 'S' DISPLAY LIKE 'E'.
  ENDIF.

ENDFORM.
