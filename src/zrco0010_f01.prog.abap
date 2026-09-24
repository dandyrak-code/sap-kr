*&---------------------------------------------------------------------*
*& Include          ZRCO0010_F01
*&---------------------------------------------------------------------*
*&---------------------------------------------------------------------*
*& Form F_INIT
*&---------------------------------------------------------------------*
FORM f_init.
  p_bukrs = 'K100'.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_GET_KOKRS
*&---------------------------------------------------------------------*
FORM f_get_kokrs.
  SELECT SINGLE kokrs
    FROM tka02
    INTO gv_kokrs
    WHERE bukrs = p_bukrs
      AND gsber = space.

  IF sy-subrc <> 0.
    SELECT kokrs
      FROM tka02
      INTO gv_kokrs
      UP TO 1 ROWS
      WHERE bukrs = p_bukrs
      ORDER BY PRIMARY KEY.
    ENDSELECT.
  ENDIF.

  IF gv_kokrs IS INITIAL.
    MESSAGE |회사코드 { p_bukrs }에 배정된 관리회계영역을 찾을 수 없습니다| TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  IF p_ist = abap_true.
    gv_wrttp = c_wrttp_ist.
  ELSE.
    gv_wrttp = c_wrttp_pln.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_GET_KTOPL
*&---------------------------------------------------------------------*
FORM f_get_ktopl.
  SELECT SINGLE ktopl
    FROM t001
    INTO gv_ktopl
    WHERE bukrs = p_bukrs.

  IF sy-subrc <> 0 OR gv_ktopl IS INITIAL.
    MESSAGE |회사코드 { p_bukrs }의 계정과목표를 찾을 수 없습니다| TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_SELECT_COSP
*&---------------------------------------------------------------------*
FORM f_select_cosp.
  SELECT bukrs, objnr, gjahr, wrttp, versn, kstar, twaer,
         wkg001, wkg002, wkg003, wkg004, wkg005, wkg006, wkg007, wkg008,
         wkg009, wkg010, wkg011, wkg012, wkg013, wkg014, wkg015, wkg016
    FROM cosp
    INTO TABLE @gt_cosp
    WHERE bukrs = @p_bukrs
      AND gjahr = @p_gjahr
      AND wrttp = @gv_wrttp
      AND versn = @p_versn
      AND objnr LIKE 'KS%'
      AND kstar IN @s_kstar.

  IF sy-subrc <> 0.
    MESSAGE '조회 조건에 해당하는 데이터가 없습니다' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_BUILD_ALV
*&---------------------------------------------------------------------*
FORM f_build_alv.
  DATA: lv_kokrs TYPE kokrs,
        lv_kostl TYPE kostl.

  LOOP AT gt_cosp INTO gs_cosp.
    lv_kokrs = gs_cosp-objnr+2(4).
    lv_kostl = gs_cosp-objnr+6(10).

    CHECK lv_kostl IN s_kostl.

    CLEAR gs_alv.
    gs_alv-bukrs  = gs_cosp-bukrs.
    gs_alv-kokrs  = lv_kokrs.
    gs_alv-kostl  = lv_kostl.
    gs_alv-kstar  = gs_cosp-kstar.
    gs_alv-wrttp  = gs_cosp-wrttp.
    gs_alv-versn  = gs_cosp-versn.
    gs_alv-gjahr  = gs_cosp-gjahr.
    gs_alv-twaer  = gs_cosp-twaer.
    gs_alv-betrag = gs_cosp-wkg001 + gs_cosp-wkg002 + gs_cosp-wkg003 + gs_cosp-wkg004
                  + gs_cosp-wkg005 + gs_cosp-wkg006 + gs_cosp-wkg007 + gs_cosp-wkg008
                  + gs_cosp-wkg009 + gs_cosp-wkg010 + gs_cosp-wkg011 + gs_cosp-wkg012
                  + gs_cosp-wkg013 + gs_cosp-wkg014 + gs_cosp-wkg015 + gs_cosp-wkg016.

    COLLECT gs_alv INTO gt_alv.
  ENDLOOP.

  IF gt_alv IS INITIAL.
    MESSAGE '표시할 데이터가 없습니다' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  SELECT kokrs, kostl, ktext
    FROM cskt
    INTO TABLE @DATA(lt_cskt)
    FOR ALL ENTRIES IN @gt_alv
    WHERE kokrs = @gt_alv-kokrs
      AND kostl  = @gt_alv-kostl
      AND spras  = @sy-langu
      AND datbi >= @sy-datum.

  SELECT saknr, txt50
    FROM skat
    INTO TABLE @DATA(lt_skat)
    FOR ALL ENTRIES IN @gt_alv
    WHERE ktopl = @gv_ktopl
      AND saknr = @gt_alv-kstar
      AND spras = @sy-langu.

  LOOP AT gt_alv ASSIGNING FIELD-SYMBOL(<fs_alv>).
    READ TABLE lt_cskt INTO DATA(ls_cskt)
      WITH KEY kokrs = <fs_alv>-kokrs
               kostl  = <fs_alv>-kostl.
    IF sy-subrc = 0.
      <fs_alv>-ktext = ls_cskt-ktext.
    ENDIF.

    READ TABLE lt_skat INTO DATA(ls_skat)
      WITH KEY saknr = <fs_alv>-kstar.
    IF sy-subrc = 0.
      <fs_alv>-kstxt = ls_skat-txt50.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_DISPLAY_ALV
*&---------------------------------------------------------------------*
FORM f_display_alv.
  gs_layout-zebra      = abap_true.
  gs_layout-cwidth_opt = abap_true.

  gt_fcat = VALUE #(
    ( fieldname = 'BUKRS'  coltext = '회사코드'     outputlen = 6  )
    ( fieldname = 'KOKRS'  coltext = '관리회계영역' outputlen = 6  )
    ( fieldname = 'KOSTL'  coltext = '코스트센터'   outputlen = 10 )
    ( fieldname = 'KTEXT'  coltext = '코스트센터명' outputlen = 20 )
    ( fieldname = 'KSTAR'  coltext = '원가요소'     outputlen = 10 hotspot = abap_true )
    ( fieldname = 'KSTXT'  coltext = '원가요소명'   outputlen = 30 )
    ( fieldname = 'WRTTP'  coltext = '금액유형'     outputlen = 4  )
    ( fieldname = 'VERSN'  coltext = '버전'         outputlen = 4  )
    ( fieldname = 'GJAHR'  coltext = '회계연도'     outputlen = 6  )
    ( fieldname = 'BETRAG' coltext = '금액'         outputlen = 16 do_sum = abap_true cfieldname = 'TWAER' )
    ( fieldname = 'TWAER'  coltext = '통화'         outputlen = 5  ) ).

  CALL FUNCTION 'REUSE_ALV_GRID_DISPLAY_LVC'
    EXPORTING
      i_callback_program      = sy-repid
      i_callback_user_command = 'F_USER_COMMAND'
      is_layout_lvc           = gs_layout
      it_fieldcat_lvc         = gt_fcat
    TABLES
      t_outtab                = gt_alv
    EXCEPTIONS
      program_error           = 1
      OTHERS                  = 2.

  IF sy-subrc <> 0.
    MESSAGE ID sy-msgid TYPE sy-msgty NUMBER sy-msgno
            WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_USER_COMMAND
*&---------------------------------------------------------------------*
FORM f_user_command USING p_ucomm    TYPE sy-ucomm
                           p_selfield TYPE slis_selfield.

  DATA: ls_alv TYPE ty_alv.

  CHECK p_ucomm = '&IC1'.
  CHECK p_selfield-fieldname = 'KSTAR'.

  READ TABLE gt_alv INTO ls_alv INDEX p_selfield-tabindex.
  CHECK sy-subrc = 0.

  " FAGLB03는 계정 필드가 MEMORY ID 'ACC'에 바인딩됨(FS10N의 'SAK'와 다름)
  SET PARAMETER ID 'ACC' FIELD ls_alv-kstar.
  SET PARAMETER ID 'BUK' FIELD ls_alv-bukrs.
  SET PARAMETER ID 'GJR' FIELD ls_alv-gjahr.

  CALL TRANSACTION 'FAGLB03' AND SKIP FIRST SCREEN.
ENDFORM.
