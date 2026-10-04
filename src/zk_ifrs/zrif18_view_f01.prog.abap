*&---------------------------------------------------------------------*
*& Include          ZRIF18_VIEW_F01
*&---------------------------------------------------------------------*

*&---------------------------------------------------------------------*
*& Form F_GET_VIEW
*&---------------------------------------------------------------------*
FORM f_get_view.

  gv_view = COND #( WHEN r_org   = abap_true THEN 'ZVIF18_ORG'
                    WHEN r_acct  = abap_true THEN 'ZVIF18_ACCT'
                    WHEN r_vol   = abap_true THEN 'ZVIF18_VOLUME'
                    WHEN r_map   = abap_true THEN 'ZVIF18_MAP'
                    WHEN r_chdr  = abap_true THEN 'ZVIF18_CYC_HDR'
                    WHEN r_cseg  = abap_true THEN 'ZVIF18_CYC_SEG'
                    WHEN r_ckey  = abap_true THEN 'ZVIF18_CYC_KEY'
                    WHEN r_cacc  = abap_true THEN 'ZVIF18_CYC_ACCT'
                    WHEN r_alc   = abap_true THEN 'ZVIF18_ALLOC'
                    WHEN r_alcr  = abap_true THEN 'ZVIF18_ALLOC_RCV'
                    WHEN r_alca  = abap_true THEN 'ZVIF18_ALLOC_ACCT'
                    WHEN r_pats  = abap_true THEN 'ZVIF18_PATS'
                    WHEN r_patsa = abap_true THEN 'ZVIF18_PATS_ACCT'
                    WHEN r_setl  = abap_true THEN 'ZVIF18_SETTLE'
                    WHEN r_setx  = abap_true THEN 'ZVIF18_SET_EXP'
                    WHEN r_seto  = abap_true THEN 'ZVIF18_SET_OBJ'
                    WHEN r_usage = abap_true THEN 'ZVIF18_USAGE'
                    WHEN r_impct = abap_true THEN 'ZVIF18_IMPACT'
                    WHEN r_gap   = abap_true THEN 'ZVIF18_GAP' ).

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_CALL_SE16N - 뷰 이름을 넘겨 SE16N 선택화면으로 이동
*&---------------------------------------------------------------------*
FORM f_call_se16n.

  SET PARAMETER ID 'DTB' FIELD gv_view.

  TRY.
      CALL TRANSACTION 'SE16N' WITH AUTHORITY-CHECK.
    CATCH cx_sy_authorization_error.
      MESSAGE 'SE16N 실행 권한이 없습니다.' TYPE 'S' DISPLAY LIKE 'E'.
  ENDTRY.

ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_DISPLAY_ALV - SE16N 없이 뷰를 바로 ALV로 조회
*&---------------------------------------------------------------------*
FORM f_display_alv.

  DATA: lr_data TYPE REF TO data,
        lo_alv  TYPE REF TO cl_salv_table,
        lv_msg  TYPE string,
        lv_head TYPE lvc_title.

  FIELD-SYMBOLS: <lt_data> TYPE STANDARD TABLE.

  TRY.
      CREATE DATA lr_data TYPE STANDARD TABLE OF (gv_view).
    CATCH cx_sy_create_data_error.
      MESSAGE |{ gv_view } 뷰를 찾을 수 없습니다(미활성?).| TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
  ENDTRY.
  ASSIGN lr_data->* TO <lt_data>.

  TRY.
      SELECT * FROM (gv_view)
        INTO TABLE @<lt_data>
        UP TO @p_max ROWS.
    CATCH cx_sy_dynamic_osql_error INTO DATA(lx_sql).
      lv_msg = lx_sql->get_text( ).
      MESSAGE lv_msg TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
  ENDTRY.

  IF <lt_data> IS INITIAL.
    MESSAGE |{ gv_view }: 데이터가 없습니다.| TYPE 'S' DISPLAY LIKE 'W'.
    RETURN.
  ENDIF.

  TRY.
      cl_salv_table=>factory( IMPORTING r_salv_table = lo_alv
                              CHANGING  t_table      = <lt_data> ).
    CATCH cx_salv_msg INTO DATA(lx_salv).
      MESSAGE lx_salv TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
  ENDTRY.

  lv_head = |{ gv_view } - { lines( <lt_data> ) }건|.
  IF p_max > 0 AND lines( <lt_data> ) >= p_max.
    lv_head = |{ lv_head } (최대 건수 { p_max }건에서 잘림)|.
  ENDIF.

  lo_alv->get_functions( )->set_all( abap_true ).
  lo_alv->get_columns( )->set_optimize( abap_true ).
  lo_alv->get_display_settings( )->set_striped_pattern( abap_true ).
  lo_alv->get_display_settings( )->set_list_header( lv_head ).
  lo_alv->display( ).

ENDFORM.
