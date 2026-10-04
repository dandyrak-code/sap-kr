*&---------------------------------------------------------------------*
*& Include          ZRFI0010_F01
*&---------------------------------------------------------------------*
*&---------------------------------------------------------------------*
*& Form f_init
*&---------------------------------------------------------------------*
FORM f_init .
  " 선택화면의 '전기기간' 입력칸에 기본값 세팅
  " selet-options
  s_poper-sign   = 'I'.                  " include 포함한다
  s_poper-option = 'BT'.                 " between (~부터 ~까지)
  s_poper-low    = '001'.                " 시작월 1월
  s_poper-high   = |0{ sy-datum+4(2) }|. " 시스템 오늘 날짜 sy-datum에서 앞의 4자리는 버리고 맨앞 2글자만 가져와 앞에 0을 붙임 예) '009'
  APPEND s_poper.                        " 완성된 값을 s_poper에 넣는다
ENDFORM.
*&---------------------------------------------------------------------*
*& Form conversion_exit
*&---------------------------------------------------------------------*
FORM conversion_exit .

  " 사용자가 화면에 1이라고만 쳐도 db길이에 맞춰 001로 변환 해주기 위함

  LOOP AT s_poper.

    CALL FUNCTION 'CONVERSION_EXIT_ALPHA_INPUT' " 문자열 빈자리에 0을 채워주는 표준 펑션
      EXPORTING
        input  = s_poper-low                    " C field
      IMPORTING
        output = s_poper-low.                   " Internal display of INPUT, any category

    CALL FUNCTION 'CONVERSION_EXIT_ALPHA_INPUT'
      EXPORTING
        input  = s_poper-high                  " C field
      IMPORTING
        output = s_poper-high.                 " Internal display of INPUT, any category

    MODIFY s_poper.

  ENDLOOP.
ENDFORM.
*&---------------------------------------------------------------------*
*& Form F_CONVERT_WBS
*&---------------------------------------------------------------------*
FORM f_convert_wbs .

  " 조회 결과를 담을 인터널 테이블 선언
  DATA: lt_prps_sel TYPE TABLE OF prps.

  " 외부 wbs -> 내부번호 range 생성(s_posid 입력이 있을 때만 수행)
  IF s_posid[] IS NOT INITIAL.

    " 외부번호(s_posid) 조건으로 db에서 내부번호(pspnr)를 조회
    SELECT pspnr, posid, post1
      FROM prps
      INTO CORRESPONDING FIELDS OF TABLE @lt_prps_sel
      WHERE posid IN @s_posid.

    IF lt_prps_sel IS INITIAL.
      MESSAGE '입력한 WBS 요소가 존재하지 않습니다.' TYPE 'S' DISPLAY LIKE 'E'.
      LEAVE LIST-PROCESSING.
    ENDIF.


    " 내부번호(pspnr)들은 loop없이 range 테이블 (lr_pspnr) 구조로 한번에 변환
    lr_pspnr = VALUE #( FOR ls IN lt_prps_sel
                  ( sign   = 'I'
                    option = 'EQ'
                    low    = ls-pspnr ) ).

  ENDIF.
ENDFORM.
*&---------------------------------------------------------------------*
*& Form F_SELECT_ACDOCA
*&---------------------------------------------------------------------*
FORM f_select_acdoca .
  SELECT rbukrs, gjahr, poper, rbusa, prctr, racct,
         rcntr, aufnr, matnr, ps_psp_pnr, hsl, rhcur
    FROM acdoca
    INTO TABLE @gt_acdoca
    WHERE rldnr       = @c_rldnr
      AND rbukrs      = @p_bukrs
      AND gjahr       = @p_gjahr
      AND poper      IN @s_poper
      AND racct      IN @s_racct
      AND rcntr      IN @s_rcntr
      AND aufnr      IN @s_aufnr
      AND ps_psp_pnr IN @lr_pspnr. " 위에서 변환한 WBS 내부 번호

  IF sy-subrc <> 0.
    MESSAGE '조회 조건에 해당하는 데이터가 없습니다' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.
ENDFORM.
*&---------------------------------------------------------------------*
*& Form F_SELECT_TEXT
*&---------------------------------------------------------------------*
FORM f_select_text .
* 계정과목표 획득(관리회계영역은 상수 c_kokrs 사용)
  SELECT SINGLE ktopl
    FROM t001
    INTO @DATA(lv_ktopl)
   WHERE bukrs = @p_bukrs.

* 중복 제거용 key 테이블 선언
  DATA: lt_key       TYPE TABLE OF ty_acdoca,
        lt_key2      TYPE TABLE OF ty_acdoca,
        lt_pspnr_key TYPE TABLE OF ty_acdoca. "wbs

* 계정 : 중복 제거 후 for all entries
  lt_key = CORRESPONDING #( gt_acdoca ).                           " 전표 데이터 복사
  SORT lt_key BY racct.                                            " 계정 코드로 정렬
  DELETE ADJACENT DUPLICATES FROM lt_key COMPARING racct.          " 똑같은 계정 코드는 1개만 남기고 다 삭제

  IF lt_key IS NOT INITIAL.                                        " 조건 테이블이 비어있으면 전체 테이블을 뒤져버리므로 방지
    SELECT saknr, txt50
      FROM skat
      INTO TABLE @gt_skat
      FOR ALL ENTRIES IN @lt_key
      WHERE spras = @sy-langu
      AND ktopl = @lv_ktopl
      AND saknr = @lt_key-racct.
  ENDIF.

* 코스트센터 : 중복 제거 후 for all entries
  lt_key2 = CORRESPONDING #( gt_acdoca ).
  SORT lt_key2 BY rcntr.
  DELETE ADJACENT DUPLICATES FROM lt_key2 COMPARING rcntr.

* 코스트센터명 조회 : 시간종속 -> 기준일자 조건 필수
  IF lt_key2 IS NOT INITIAL.
    SELECT kostl, ktext
      FROM cskt
      INTO TABLE @gt_cskt
      FOR ALL ENTRIES IN @lt_key2
      WHERE spras = @sy-langu
      AND kokrs = @c_kokrs
      AND kostl = @lt_key2-rcntr
      AND datbi >= @sy-datum.
  ENDIF.

* wbs
  lt_pspnr_key = CORRESPONDING #( gt_acdoca ).
  SORT lt_pspnr_key BY ps_psp_pnr.
  DELETE ADJACENT DUPLICATES FROM lt_pspnr_key COMPARING ps_psp_pnr.

  DELETE lt_pspnr_key WHERE ps_psp_pnr IS INITIAL.

  IF lt_pspnr_key IS NOT INITIAL.
    SELECT posid, post1, pspnr
      FROM prps
      INTO TABLE @gt_prps
      FOR ALL ENTRIES IN @lt_pspnr_key
      WHERE pspnr = @lt_pspnr_key-ps_psp_pnr.
  ENDIF.


ENDFORM.
*&---------------------------------------------------------------------*
*& Form F_BUILD_OUTPUT
*&---------------------------------------------------------------------*
FORM f_build_output .
  DATA: lv_poper_2 TYPE char2. " 전기기간 뒷자리 2개만 담아둘 변수

  CLEAR gt_alv.

  LOOP AT gt_acdoca INTO gs_acdoca.
    CLEAR gs_alv.
    MOVE-CORRESPONDING gs_acdoca TO gs_alv.

    " ZYEARMON 가공
    lv_poper_2 = gs_acdoca-poper+1(2).
    gs_alv-zyearmon = gs_acdoca-gjahr && '/' && lv_poper_2.

    " 계정명 텍스트 매핑
    READ TABLE gt_skat INTO DATA(ls_skat) WITH KEY saknr = gs_acdoca-racct.
    IF sy-subrc = 0.
      gs_alv-txt50 = ls_skat-txt50.
    ENDIF.

    " 코스트센터명 텍스트 매핑
    READ TABLE gt_cskt INTO DATA(ls_cskt) WITH KEY kostl = gs_acdoca-rcntr.
    IF sy-subrc = 0.
      gs_alv-ktext = ls_cskt-ktext.
    ENDIF.

    " wbs매핑
    IF gs_acdoca-ps_psp_pnr IS NOT INITIAL.
      READ TABLE gt_prps INTO DATA(ls_prps) WITH KEY pspnr = gs_acdoca-ps_psp_pnr.
      IF sy-subrc = 0.
        gs_alv-posid = ls_prps-posid.
        gs_alv-post1 = ls_prps-post1.
      ENDIF.
    ENDIF.

    " 손익센터 alpha
    " 0000001000으로 저장된 값을 1000으로
    IF gs_alv-prctr IS NOT INITIAL. " 손익센터 값이 존재할 경우에만
      CALL FUNCTION 'CONVERSION_EXIT_ALPHA_OUTPUT'
        EXPORTING
          input  = gs_alv-prctr                 " Any ABAP field
        IMPORTING
          output = gs_alv-prctr.                  " External INPUT display, C field
    ENDIF.

    " 계정 ALPHA
    IF gs_alv-racct IS NOT INITIAL.
      CALL FUNCTION 'CONVERSION_EXIT_ALPHA_OUTPUT'
        EXPORTING
          input  = gs_alv-racct                 " Any ABAP field
        IMPORTING
          output = gs_alv-racct.                 " External INPUT display, C field
    ENDIF.

    IF gs_alv-rcntr IS NOT INITIAL.
      CALL FUNCTION 'CONVERSION_EXIT_ALPHA_OUTPUT'
        EXPORTING
          input  = gs_alv-rcntr                  " Any ABAP field
        IMPORTING
          output = gs_alv-rcntr.                  " External INPUT display, C field
    ENDIF.

    APPEND gs_alv TO gt_alv.
  ENDLOOP.
ENDFORM.
*&---------------------------------------------------------------------*
*& Form create_object_0100
*&---------------------------------------------------------------------*
FORM create_object_0100 .
  CREATE OBJECT go_docking
    EXPORTING
      repid     = sy-repid                                     " Report to Which This Docking Control is Linked
      dynnr     = sy-dynnr                                     " Screen to Which This Docking Control is Linked
      side      = cl_gui_docking_container=>dock_at_bottom     " Side to Which Control is Docked
      extension = 3000.                                        " Control Extension

  CREATE OBJECT go_alv
    EXPORTING
      i_parent = go_docking.                    " Parent Container

  CREATE OBJECT go_event_receiver.
  SET HANDLER go_event_receiver->handle_hotspot_click FOR go_alv.
ENDFORM.
*&---------------------------------------------------------------------*
*& Form set_alv_layout_0100
*&---------------------------------------------------------------------*
FORM set_alv_layout_0100 .
  CLEAR gs_layout.
  gs_layout-zebra      = 'X'.
  gs_layout-cwidth_opt = 'X'.
  gs_layout-sel_mode   = 'D'.
ENDFORM.
*&---------------------------------------------------------------------*
*& Form set_alv_fieldcat_0100
*&---------------------------------------------------------------------*
FORM set_alv_fieldcat_0100 .
  " 필드 카탈로그 테이블 초기화
  CLEAR: gs_fcat, gt_fcat[].

  " 1. 년월
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'ZYEARMON'.
  gs_fcat-coltext   = TEXT-t03. "'년월'.
  APPEND gs_fcat TO gt_fcat.

  " 2. 회사코드
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'RBUKRS'.
  gs_fcat-coltext   = TEXT-t04. "'회사코드'.
  APPEND gs_fcat TO gt_fcat.

  " 3. 사업영역
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'RBUSA'.
  gs_fcat-coltext   = TEXT-t05."'사업영역'.
  APPEND gs_fcat TO gt_fcat.

  " 4. 손익센터
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'PRCTR'.
  gs_fcat-coltext   = TEXT-t06. "'손익센터'.
  APPEND gs_fcat TO gt_fcat.

  " 5. 계정
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'RACCT'.
  gs_fcat-coltext   = TEXT-t07. "'계정'.
  gs_fcat-hotspot   = 'X'.
  APPEND gs_fcat TO gt_fcat.

  " 6. 계정명
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'TXT50'.
  gs_fcat-coltext   = TEXT-t08. "'계정명'.
  APPEND gs_fcat TO gt_fcat.

  " 7. 코스트센터
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'RCNTR'.
  gs_fcat-coltext   = TEXT-t09. "'코스트센터'.
  gs_fcat-hotspot   = 'X'.
  APPEND gs_fcat TO gt_fcat.

  " 8. 코스트센터명
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'KTEXT'.
  gs_fcat-coltext   = TEXT-t10. "'코스트센터명'.
  APPEND gs_fcat TO gt_fcat.

  " 9. 오더
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'AUFNR'.
  gs_fcat-coltext   = TEXT-t11. "'오더'.
  APPEND gs_fcat TO gt_fcat.

  " 10. 자재코드
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'MATNR'.
  gs_fcat-coltext   = TEXT-t12. " '자재코드'.
  APPEND gs_fcat TO gt_fcat.

  " 11. WBS
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'POSID'.
  gs_fcat-coltext   = TEXT-t13."'WBS'.
  gs_fcat-hotspot   = 'X'.
  APPEND gs_fcat TO gt_fcat.

  " 12. WBS명
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'POST1'.
  gs_fcat-coltext   = TEXT-t14. "'WBS명'.
  APPEND gs_fcat TO gt_fcat.

  " 13. 금액(현지통화): 금액 필드는 통화키 참조와 합계 기능이 필요
  CLEAR gs_fcat.
  gs_fcat-fieldname  = 'HSL'.
  gs_fcat-coltext    = TEXT-t15. "'금액(현지통화)'.
  gs_fcat-cfieldname = 'RHCUR'. " 통화키 필드 참조
  gs_fcat-do_sum     = 'X'.     " 합계 활성화
  gs_fcat-hotspot   = 'X'.
  APPEND gs_fcat TO gt_fcat.

  " 14. 통화키
  CLEAR gs_fcat.
  gs_fcat-fieldname = 'RHCUR'.
  gs_fcat-coltext   = TEXT-t16. "'통화키'.
  APPEND gs_fcat TO gt_fcat.

ENDFORM.
*&---------------------------------------------------------------------*
*& Form set_alv_data_0100
*&---------------------------------------------------------------------*
FORM set_alv_data_0100 .
  CALL METHOD go_alv->set_table_for_first_display
    EXPORTING
      is_layout       = gs_layout                " Layout
    CHANGING
      it_outtab       = gt_alv                   " Output Table
      it_fieldcatalog = gt_fcat.                 " Field Catalog
ENDFORM.
*&---------------------------------------------------------------------*
*& Form alv_cl_hotspot_click
*&---------------------------------------------------------------------*
*& text
*&---------------------------------------------------------------------*
*&      --> E_ROW_ID
*&      --> E_COLUMN_ID
*&      --> ES_ROW_NO
*&---------------------------------------------------------------------*
FORM alv_cl_hotspot_click  USING    ps_row      TYPE lvc_s_row
                                    ps_column   TYPE lvc_s_col
                                    ps_row_no   TYPE lvc_s_roid.

  READ TABLE gt_alv INTO DATA(ls_alv) INDEX ps_row-index.

  IF sy-subrc <> 0.
    RETURN. "EXIT.
  ENDIF.

  CASE ps_column-fieldname.
    WHEN 'RCNTR'. " 코스트센터

      IF ls_alv-rcntr IS NOT INITIAL.
        SET PARAMETER ID 'CAC' FIELD ls_alv-rbukrs.
        SET PARAMETER ID 'KOS' FIELD ls_alv-rcntr.
        CALL TRANSACTION 'KS03' AND SKIP FIRST SCREEN.
      ENDIF.

    WHEN 'RACCT'. " 계정

      IF ls_alv-racct IS NOT INITIAL.
        SET PARAMETER ID 'SAK' FIELD ls_alv-racct.
        SET PARAMETER ID 'BUK' FIELD ls_alv-rbukrs.
        CALL TRANSACTION 'FS00' AND SKIP FIRST SCREEN.
      ENDIF.

    WHEN 'POSID'. " WBS

      IF ls_alv-posid IS NOT INITIAL.
        SET PARAMETER ID 'PRO' FIELD ls_alv-posid.
        CALL TRANSACTION 'CJ03' AND SKIP FIRST SCREEN.
      ENDIF.

    WHEN 'HSL'.   " 금액

      IF ls_alv-hsl IS NOT INITIAL.
        SET PARAMETER ID 'ACC' FIELD ls_alv-racct.
        SET PARAMETER ID 'BUK' FIELD ls_alv-rbukrs.
        SET PARAMETER ID 'GJR' FIELD p_gjahr.
        CALL TRANSACTION 'FAGLB03' AND SKIP FIRST SCREEN.
      ENDIF.

  ENDCASE.

ENDFORM.
