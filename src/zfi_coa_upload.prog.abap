*&---------------------------------------------------------------------*
*& Report  ZFI_COA_UPLOAD
*&---------------------------------------------------------------------*
*& 목적    : 엑셀(COA_upload.xlsx)을 읽어 G/L 계정마스터(SKA1/SKAT/SKB1/
*&           CSKB)를 FS00 배치인풋으로 일괄 생성·변경한다.
*& 대상    : SAP S/4HANA (G/L Account Type 기반 계정마스터)
*& 작성    : Dream Frontier
*&
*& 처리흐름 1) 파일 읽기        : XLSX 직접 읽기 / TAB구분 TXT 백업경로
*&          2) 변환·정규화      : 계정 10자리, 정렬키 3자리, 원가요소범주 2자리,
*&                                전각공백(U+3000)·NBSP 제거
*&          3) 사전 검증        : 마스터 존재, 계정그룹/필드상태그룹/세금코드/
*&                                정렬키 컨피그, 대사계정↔미결항목 모순
*&          4) 실행             : 테스트런 / CALL TRANSACTION / 배치인풋 세션
*&          5) 결과             : ALV 로그 (성공·경고·오류·스킵 + SAP 메시지)
*&
*& ★ 중요 : BDC 화면 필드명은 릴리즈/화면변형에 따라 다를 수 있다.
*&          최초 1회 SHDB(FS00) 레코딩으로 아래 CONSTANTS 블록을 검증할 것.
*&---------------------------------------------------------------------*
*** 주석을 수정하다 ****
REPORT zfi_coa_upload.

TYPE-POOLS: icon.

*&---------------------------------------------------------------------*
*& 1. 타입 선언
*&---------------------------------------------------------------------*
TYPES: BEGIN OF ty_raw,            "엑셀/텍스트 1행 (21개 컬럼, 위치 기준)
         saknr     TYPE string,    " 01 계정코드
         acctype   TYPE string,    " 02 G/L 계정유형 (X/P/S/N/C)
         ktoks     TYPE string,    " 03 계정그룹
         txt20_ko  TYPE string,    " 04 약식텍스트(한글)
         txt50_ko  TYPE string,    " 05 명칭(한글)
         txt20_en  TYPE string,    " 06 약식텍스트(영문)
         txt50_en  TYPE string,    " 07 명칭(영문)
         mitkz     TYPE string,    " 08 대사계정유형
         xmitk     TYPE string,    " 09 대사계정 입력가능
         xopvw     TYPE string,    " 10 미결항목관리
         zuawa     TYPE string,    " 11 정렬키
         fstag     TYPE string,    " 12 필드상태그룹
         xsalh     TYPE string,    " 13 현지통화로만 잔액관리
         xintb     TYPE string,    " 14 자동전기만 허용
         mwskz     TYPE string,    " 15 세금범주
         xmwno     TYPE string,    " 16 세금없이 전기허용
         katyp     TYPE string,    " 17 원가요소범주
         xgkon     TYPE string,    " 18 현금흐름 관련
         func_area TYPE string,    " 19 기능영역
         ce90      TYPE string,    " 20 원가요소 90 존재
         waers     TYPE string,    " 21 계정통화
       END OF ty_raw,
       tt_raw TYPE STANDARD TABLE OF ty_raw WITH EMPTY KEY.

TYPES: BEGIN OF ty_acc,            "변환 완료 데이터
         idx       TYPE i,
         srcrow    TYPE i,
         saknr     TYPE ska1-saknr,
         acctype   TYPE c LENGTH 1,
         xbilk     TYPE c LENGTH 1,
         ktoks     TYPE ska1-ktoks,
         txt20     TYPE skat-txt20,
         txt50     TYPE skat-txt50,
         mitkz     TYPE skb1-mitkz,
         xmitk     TYPE c LENGTH 1,
         xopvw     TYPE c LENGTH 1,
         zuawa     TYPE skb1-zuawa,
         fstag     TYPE skb1-fstag,
         xsalh     TYPE c LENGTH 1,
         xintb     TYPE c LENGTH 1,
         mwskz     TYPE skb1-mwskz,
         xmwno     TYPE c LENGTH 1,
         katyp     TYPE c LENGTH 2,
         xgkon     TYPE c LENGTH 1,
         fkber     TYPE c LENGTH 16,
         waers     TYPE skb1-waers,
         exist_coa TYPE abap_bool,   "SKA1 존재
         exist_cc  TYPE abap_bool,   "SKB1 존재
       END OF ty_acc,
       tt_acc TYPE STANDARD TABLE OF ty_acc WITH EMPTY KEY.

TYPES: BEGIN OF ty_log,
         icon   TYPE icon_d,
         srcrow TYPE i,
         saknr  TYPE ska1-saknr,
         txt20  TYPE skat-txt20,
         action TYPE c LENGTH 10,     " 생성 / 변경 / 스킵 / 오류 / 검증
         status TYPE c LENGTH 1,      " S 성공 / W 경고 / E 오류 / I 스킵
         msgtxt TYPE c LENGTH 200,
         msgid  TYPE sy-msgid,
         msgno  TYPE sy-msgno,
       END OF ty_log,
       tt_log TYPE STANDARD TABLE OF ty_log WITH EMPTY KEY.

*&---------------------------------------------------------------------*
*& 2. BDC 화면 상수  ★ SHDB(FS00) 레코딩으로 검증 후 확정
*&---------------------------------------------------------------------*
CONSTANTS:
  gc_tcode     TYPE tcode    VALUE 'FS00',
  gc_prog      TYPE bdc_prog VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN',
  gc_dynp      TYPE bdc_dynr VALUE '2001',
  "-- OK-Code (SHDB 레코딩 실측값) -------------------------------------
  gc_ok_gltyp  TYPE c LENGTH 20 VALUE '=GLACC_TYPE', "계정유형 변경 이벤트
  gc_ok_enter  TYPE c LENGTH 20 VALUE '=ENTER',      "엔터(검증)
  gc_ok_save   TYPE c LENGTH 20 VALUE '=SAVE',       "저장
  gc_tab_ctrl  TYPE c LENGTH 20 VALUE '=TAB02',      "통제데이터 탭
  gc_tab_bank  TYPE c LENGTH 20 VALUE '=TAB03',      "생성/은행/이자 탭
  "-- 화면 필드명 (SHDB 레코딩 실측값) ---------------------------------
  gc_f_saknr   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_KEY-SAKNR',
  gc_f_bukrs   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_KEY-BUKRS',
  gc_f_ktoks   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_COA-KTOKS',
  gc_f_type    TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_COA-GLACCOUNT_TYPE',
  gc_f_txt20   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_COA-TXT20_ML',
  gc_f_txt50   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_COA-TXT50_ML',
  gc_f_fkber   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_COA-FUNC_AREA',
  gc_f_waers   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-WAERS',
  gc_f_xsalh   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-XSALH',
  gc_f_mwskz   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-MWSKZ',
  gc_f_xmwno   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-XMWNO',
  gc_f_mitkz   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-MITKZ',
  gc_f_xmitk   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-XMITK',
  gc_f_xopvw   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-XOPVW',
  gc_f_zuawa   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-ZUAWA',
  gc_f_fstag   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-FSTAG',
  gc_f_xintb   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-XINTB',
  gc_f_xgkon   TYPE c LENGTH 40 VALUE 'GLACCOUNT_SCREEN_CCODE-XGKON',
  "-- 서브스크린 영역 (BDC_SUBSCR) --------------------------------------
  " ★ GLACCOUNT_SCREEN_CAREA-KATYP 은 서브스크린 2401AREA3 에 있다.
  "   BDC_SUBSCR 로 해당 서브스크린을 먼저 지정해야 값이 반영된다.
  gc_s_head    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2011HEADER',
  gc_s_tab     TYPE c LENGTH 60 VALUE 'SAPLATAB                                0100TABSTRIP',
  gc_s_subsc   TYPE c LENGTH 60 VALUE 'SAPLATAB                                0200SUBSC',
  gc_s_a6      TYPE c LENGTH 60 VALUE 'SAPLATAB                                0300AREA6',
  gc_s_a7      TYPE c LENGTH 60 VALUE 'SAPLATAB                                0300AREA7',
  gc_s_a4a     TYPE c LENGTH 60 VALUE 'SAPLATAB                                0300AREA4',
  gc_s_a5a     TYPE c LENGTH 60 VALUE 'SAPLATAB                                0300AREA5',
  gc_s_t1a1    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2102AREA1',
  gc_s_t1a2    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2112AREA2',
  gc_s_t1a3    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2101AREA3',
  gc_s_t1a4    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2103AREA4',
  gc_s_t1a5    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2501AREA5',
  gc_s_t2a1    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2201AREA1',
  gc_s_t2a2    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2202AREA2',
  gc_s_t2a3    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2401AREA3',
  gc_s_t2a4    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          8001AREA4',
  gc_s_t2a5    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2206AREA5',
  gc_s_t3a1    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2203AREA1',
  gc_s_t3a2    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2204AREA2',
  gc_s_t3a3    TYPE c LENGTH 60 VALUE 'SAPLGL_ACCOUNT_MASTER_MAINTAIN          2205AREA3'.

*&---------------------------------------------------------------------*
*& 3. 전역 데이터
*&---------------------------------------------------------------------*
DATA: gt_raw  TYPE tt_raw,
      gt_acc  TYPE tt_acc,
      gt_log  TYPE tt_log,
      gt_bdc  TYPE STANDARD TABLE OF bdcdata,
      gt_msg  TYPE STANDARD TABLE OF bdcmsgcoll,
      gv_open TYPE abap_bool.

*&---------------------------------------------------------------------*
*& 4. 선택화면
*&---------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE text-b01.   "파일
PARAMETERS: p_file  TYPE rlgrap-filename LOWER CASE OBLIGATORY,
            p_sheet TYPE i DEFAULT 1,      "XLSX 시트 번호
            p_head  TYPE i DEFAULT 2.      "헤더 행 수 (기술명+한글라벨 2줄)
SELECTION-SCREEN END OF BLOCK b1.

SELECTION-SCREEN BEGIN OF BLOCK b2 WITH FRAME TITLE text-b02.   "대상
PARAMETERS: p_ktopl TYPE ska1-ktopl OBLIGATORY,
            p_bukrs TYPE skb1-bukrs OBLIGATORY.
SELECTION-SCREEN END OF BLOCK b2.

SELECTION-SCREEN BEGIN OF BLOCK b3 WITH FRAME TITLE text-b03.   "실행옵션
PARAMETERS: p_test TYPE abap_bool AS CHECKBOX DEFAULT 'X',  "테스트런(검증만)
            p_chg  TYPE abap_bool AS CHECKBOX DEFAULT ' ',  "기존계정도 변경
            p_ccd  TYPE abap_bool AS CHECKBOX DEFAULT 'X',  "회사코드데이터 포함
            p_cate TYPE abap_bool AS CHECKBOX DEFAULT 'X',  "원가요소범주 반영
            p_max  TYPE i DEFAULT 0.                        "최대건수(0=전체)
SELECTION-SCREEN SKIP.
PARAMETERS: p_mode  TYPE ctu_mode DEFAULT 'N',              "N/E/A
            p_sess  TYPE abap_bool AS CHECKBOX DEFAULT ' ', "배치인풋 세션
            p_group TYPE apqi-groupid DEFAULT 'ZCOA_UPLOAD'.
SELECTION-SCREEN SKIP.
* 진단 옵션
PARAMETERS: p_dbg   TYPE abap_bool AS CHECKBOX DEFAULT ' ', "첫 건 BDC 표시
            p_defsz TYPE abap_bool AS CHECKBOX DEFAULT 'X', "표준화면크기 강제
            p_nobin TYPE abap_bool AS CHECKBOX DEFAULT ' '. "SY-BINPT 억제
SELECTION-SCREEN END OF BLOCK b3.

SELECTION-SCREEN BEGIN OF BLOCK b4 WITH FRAME TITLE text-b04.   "고급(BDC 보정)
PARAMETERS: p_okcre TYPE c LENGTH 20 DEFAULT '=ACC_CRE',   "생성 OK-Code
            p_okchg TYPE c LENGTH 20 DEFAULT '=ACC_CHA',   "변경 OK-Code
            p_fkaty TYPE c LENGTH 40
                    DEFAULT 'GLACCOUNT_SCREEN_CAREA-KATYP', "원가요소범주 필드
            p_subs  TYPE abap_bool AS CHECKBOX DEFAULT 'X'. "BDC_SUBSCR 전송
SELECTION-SCREEN SKIP.
* 화면 흐름
*   흐름2 (기본) : ACC_CRE → GLACC_TYPE → TAB02 → TAB03 → ENTER → SAVE
*                  =GLACC_TYPE 후에도 화면은 '유형/명칭' 탭에 머무른다는 것이
*                  메시지 00 349 로 확인됨 → 반드시 =TAB02 로 탭을 옮겨야 한다
*   흐름3        : ACC_CRE → GLACC_TYPE → TAB03 → SAVE  (TAB02 생략)
*   흐름1        : ACC_CRE → TAB02 → TAB03 → SAVE       (유형변경 이벤트 생략)
PARAMETERS: p_flow2 RADIOBUTTON GROUP fl DEFAULT 'X',
            p_flow3 RADIOBUTTON GROUP fl,
            p_flow1 RADIOBUTTON GROUP fl.
SELECTION-SCREEN END OF BLOCK b4.

*&---------------------------------------------------------------------*
*& 5. 이벤트
*&---------------------------------------------------------------------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_file.
  PERFORM f4_file CHANGING p_file.

AT SELECTION-SCREEN.
  PERFORM check_selection.

START-OF-SELECTION.
  PERFORM read_file.
  IF gt_raw IS INITIAL.
    MESSAGE '업로드할 데이터가 없습니다.' TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  PERFORM convert_data.
  PERFORM check_master_exist.
  PERFORM validate_data.

  IF p_dbg = abap_true AND gt_acc IS NOT INITIAL.
    PERFORM show_bdc_preview.          "첫 건의 BDC 를 SHDB 와 대조
  ENDIF.

  IF p_test = abap_false.
    PERFORM process_upload.
  ENDIF.

END-OF-SELECTION.
  PERFORM display_log.

*&---------------------------------------------------------------------*
*& F4 : 파일 선택 대화상자
*&---------------------------------------------------------------------*
FORM f4_file CHANGING cv_file TYPE rlgrap-filename.
  DATA: lt_files TYPE filetable,
        lv_rc    TYPE i,
        lv_act   TYPE i.

  cl_gui_frontend_services=>file_open_dialog(
    EXPORTING
      window_title   = 'COA 업로드 파일 선택'
      file_filter    = 'Excel (*.xlsx)|*.xlsx|Text (*.txt)|*.txt|All (*.*)|*.*'
      multiselection = abap_false
    CHANGING
      file_table     = lt_files
      rc             = lv_rc
      user_action    = lv_act
    EXCEPTIONS
      OTHERS         = 1 ).

  IF sy-subrc = 0 AND lv_act = cl_gui_frontend_services=>action_ok.
    READ TABLE lt_files INTO DATA(ls_file) INDEX 1.
    IF sy-subrc = 0.
      cv_file = ls_file-filename.
    ENDIF.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 선택화면 검증
*&---------------------------------------------------------------------*
FORM check_selection.
  DATA: lv_msg   TYPE string,
        lv_cc_coa TYPE t001-ktopl,
        lv_dummy TYPE t004-ktopl.

  CHECK sy-ucomm = 'ONLI' OR sy-ucomm = 'SJOB'.

  SELECT SINGLE ktopl FROM t004 INTO lv_dummy WHERE ktopl = p_ktopl.
  IF sy-subrc <> 0.
    lv_msg = |계정과목표 { p_ktopl } 가 존재하지 않습니다.|.
    MESSAGE lv_msg TYPE 'E'.
  ENDIF.

  SELECT SINGLE ktopl FROM t001 INTO lv_cc_coa WHERE bukrs = p_bukrs.
  IF sy-subrc <> 0.
    lv_msg = |회사코드 { p_bukrs } 가 존재하지 않습니다.|.
    MESSAGE lv_msg TYPE 'E'.
  ELSEIF lv_cc_coa <> p_ktopl.
    lv_msg = |회사코드 { p_bukrs } 의 계정과목표는 { lv_cc_coa } 입니다.|.
    MESSAGE lv_msg TYPE 'E'.
  ENDIF.

  IF p_test = abap_false AND p_sess = abap_false AND p_mode = 'A'.
    MESSAGE '실행모드 A(전체화면)는 대량처리에 부적합합니다. N 권장.' TYPE 'W'.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 파일 읽기 (확장자로 XLSX / TXT 자동 판별)
*&---------------------------------------------------------------------*
FORM read_file.
  DATA(lv_name) = to_lower( CONV string( p_file ) ).

  IF lv_name CP '*.xlsx' OR lv_name CP '*.xls'.
    PERFORM read_xlsx.
  ELSE.
    PERFORM read_txt.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& XLSX 읽기 : cl_fdt_xl_spreadsheet (컬럼은 이름이 아닌 '위치' 기준 매핑)
*&---------------------------------------------------------------------*
FORM read_xlsx.
  DATA: lt_bin   TYPE solix_tab,
        lv_len   TYPE i,
        lv_xstr  TYPE xstring,
        lv_skip  TYPE i,
        lv_msg   TYPE string,
        ls_raw   TYPE ty_raw.

  FIELD-SYMBOLS: <lt_data> TYPE STANDARD TABLE,
                 <lv_src>  TYPE any,
                 <lv_tgt>  TYPE any.

  cl_gui_frontend_services=>gui_upload(
    EXPORTING  filename   = CONV string( p_file )
               filetype   = 'BIN'
    IMPORTING  filelength = lv_len
    CHANGING   data_tab   = lt_bin
    EXCEPTIONS OTHERS     = 1 ).
  IF sy-subrc <> 0.
    MESSAGE '엑셀 파일을 읽을 수 없습니다. 경로 및 파일 열림 여부를 확인하세요.'
            TYPE 'E'.
  ENDIF.

  CALL FUNCTION 'SCMS_BINARY_TO_XSTRING'
    EXPORTING  input_length = lv_len
    IMPORTING  buffer       = lv_xstr
    TABLES     binary_tab   = lt_bin
    EXCEPTIONS OTHERS       = 1.

  TRY.
      DATA(lo_xl) = NEW cl_fdt_xl_spreadsheet(
                          document_name = CONV string( p_file )
                          xdocument     = lv_xstr ).

      lo_xl->if_fdt_doc_spreadsheet~get_worksheet_names(
        IMPORTING worksheet_names = DATA(lt_ws) ).

      DATA(lv_idx) = COND i( WHEN p_sheet > 0 THEN p_sheet ELSE 1 ).
      IF lines( lt_ws ) < lv_idx.
        lv_msg = |시트 { lv_idx } 가 없습니다. (총 { lines( lt_ws ) } 개)|.
        MESSAGE lv_msg TYPE 'E'.
      ENDIF.

      DATA(lr_tab) = lo_xl->if_fdt_doc_spreadsheet~get_itab_from_worksheet(
                       lt_ws[ lv_idx ] ).
    CATCH cx_root INTO DATA(lx).
      lv_msg = |엑셀 파싱 실패: { lx->get_text( ) }|.
      MESSAGE lv_msg TYPE 'E'.
  ENDTRY.

  ASSIGN lr_tab->* TO <lt_data>.
  IF <lt_data> IS NOT ASSIGNED.
    MESSAGE '엑셀 데이터를 읽지 못했습니다.' TYPE 'E'.
  ENDIF.

  " cl_fdt_xl_spreadsheet 는 첫 행을 컬럼명으로 소비 → 남은 헤더 행만 스킵
  lv_skip = COND i( WHEN p_head > 0 THEN p_head - 1 ELSE 0 ).

  LOOP AT <lt_data> ASSIGNING FIELD-SYMBOL(<ls_row>).
    IF sy-tabix <= lv_skip.
      CONTINUE.
    ENDIF.

    CLEAR ls_raw.
    DO 21 TIMES.
      DATA(lv_col) = sy-index.
      ASSIGN COMPONENT lv_col OF STRUCTURE <ls_row>  TO <lv_src>.
      ASSIGN COMPONENT lv_col OF STRUCTURE ls_raw    TO <lv_tgt>.
      IF <lv_src> IS ASSIGNED AND <lv_tgt> IS ASSIGNED.
        <lv_tgt> = |{ <lv_src> }|.
      ENDIF.
      UNASSIGN: <lv_src>, <lv_tgt>.
    ENDDO.

    IF ls_raw-saknr IS NOT INITIAL.
      APPEND ls_raw TO gt_raw.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& TAB 구분 텍스트 읽기 (백업 경로 : 엑셀 파싱 불가 시)
*&---------------------------------------------------------------------*
FORM read_txt.
  TYPES: BEGIN OF ty_txt,
           c01 TYPE c LENGTH 20, c02 TYPE c LENGTH 3,  c03 TYPE c LENGTH 10,
           c04 TYPE c LENGTH 40, c05 TYPE c LENGTH 60, c06 TYPE c LENGTH 40,
           c07 TYPE c LENGTH 60, c08 TYPE c LENGTH 3,  c09 TYPE c LENGTH 3,
           c10 TYPE c LENGTH 3,  c11 TYPE c LENGTH 10, c12 TYPE c LENGTH 10,
           c13 TYPE c LENGTH 3,  c14 TYPE c LENGTH 3,  c15 TYPE c LENGTH 5,
           c16 TYPE c LENGTH 3,  c17 TYPE c LENGTH 5,  c18 TYPE c LENGTH 3,
           c19 TYPE c LENGTH 20, c20 TYPE c LENGTH 5,  c21 TYPE c LENGTH 5,
         END OF ty_txt.

  DATA: lt_txt TYPE STANDARD TABLE OF ty_txt,
        ls_r   TYPE ty_raw.

  cl_gui_frontend_services=>gui_upload(
    EXPORTING  filename            = CONV string( p_file )
               filetype            = 'ASC'
               has_field_separator = 'X'
    CHANGING   data_tab            = lt_txt
    EXCEPTIONS OTHERS              = 1 ).
  IF sy-subrc <> 0.
    MESSAGE '텍스트 파일을 읽을 수 없습니다.' TYPE 'E'.
  ENDIF.

  LOOP AT lt_txt INTO DATA(ls_txt).
    CHECK sy-tabix > p_head.
    CLEAR ls_r.
    ls_r-saknr     = ls_txt-c01.  ls_r-acctype = ls_txt-c02.
    ls_r-ktoks     = ls_txt-c03.  ls_r-txt20_ko = ls_txt-c04.
    ls_r-txt50_ko  = ls_txt-c05.  ls_r-txt20_en = ls_txt-c06.
    ls_r-txt50_en  = ls_txt-c07.  ls_r-mitkz    = ls_txt-c08.
    ls_r-xmitk     = ls_txt-c09.  ls_r-xopvw    = ls_txt-c10.
    ls_r-zuawa     = ls_txt-c11.  ls_r-fstag    = ls_txt-c12.
    ls_r-xsalh     = ls_txt-c13.  ls_r-xintb    = ls_txt-c14.
    ls_r-mwskz     = ls_txt-c15.  ls_r-xmwno    = ls_txt-c16.
    ls_r-katyp     = ls_txt-c17.  ls_r-xgkon    = ls_txt-c18.
    ls_r-func_area = ls_txt-c19.  ls_r-ce90     = ls_txt-c20.
    ls_r-waers     = ls_txt-c21.
    IF ls_r-saknr IS NOT INITIAL.
      APPEND ls_r TO gt_raw.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& 문자열 정규화 : 전각공백(U+3000)/NBSP 제거 후 CONDENSE
*&---------------------------------------------------------------------*
FORM clean_value CHANGING cv_val TYPE string.
  DATA: lv_ideo TYPE c LENGTH 1,
        lv_nbsp TYPE c LENGTH 1.

  lv_ideo = cl_abap_conv_in_ce=>uccp( '3000' ).   "IDEOGRAPHIC SPACE
  lv_nbsp = cl_abap_conv_in_ce=>uccp( '00A0' ).   "NO-BREAK SPACE

  REPLACE ALL OCCURRENCES OF lv_ideo IN cv_val WITH space.
  REPLACE ALL OCCURRENCES OF lv_nbsp IN cv_val WITH space.
  CONDENSE cv_val.
ENDFORM.

*&---------------------------------------------------------------------*
*& 숫자 문자열 좌측 0 채움 (정렬키 3자리 / 원가요소범주 2자리)
*&---------------------------------------------------------------------*
FORM lpad_zero USING iv_in TYPE string iv_len TYPE i
               CHANGING cv_out TYPE any.
  DATA: lv_v TYPE string,
        lv_n TYPE i.

  lv_v = iv_in.
  CONDENSE lv_v NO-GAPS.
  CHECK lv_v IS NOT INITIAL.

  IF lv_v CO '0123456789'.
    lv_n = iv_len - strlen( lv_v ).
    WHILE lv_n > 0.
      lv_v = |0{ lv_v }|.
      lv_n = lv_n - 1.
    ENDWHILE.
  ENDIF.
  cv_out = lv_v.
ENDFORM.

*&---------------------------------------------------------------------*
*& 변환 / 정규화
*&---------------------------------------------------------------------*
FORM convert_data.
  DATA: ls_acc  TYPE ty_acc,
        lv_i    TYPE i,
        lv_num  TYPE string,
        lv_tmp  TYPE string,
        lv_cwae TYPE t001-waers.

  SELECT SINGLE waers FROM t001 INTO lv_cwae WHERE bukrs = p_bukrs.

  LOOP AT gt_raw INTO DATA(ls_raw).
    lv_i = lv_i + 1.
    IF p_max > 0 AND lv_i > p_max.
      EXIT.
    ENDIF.

    "--- 전 컬럼 오염문자 제거 ---------------------------------------
    DO 21 TIMES.
      ASSIGN COMPONENT sy-index OF STRUCTURE ls_raw TO FIELD-SYMBOL(<lv_f>).
      IF <lv_f> IS ASSIGNED.
        PERFORM clean_value CHANGING <lv_f>.
      ENDIF.
      UNASSIGN <lv_f>.
    ENDDO.

    CLEAR ls_acc.
    ls_acc-idx    = lv_i.
    ls_acc-srcrow = p_head + lv_i.

    "--- 계정코드 : 숫자만 추출 → ALPHA 변환(10자리 선행 0) -----------
    lv_num = ls_raw-saknr.
    REPLACE ALL OCCURRENCES OF REGEX '[^0-9]' IN lv_num WITH ''.
    IF lv_num IS INITIAL.
      CONTINUE.
    ENDIF.
    CALL FUNCTION 'CONVERSION_EXIT_ALPHA_INPUT'
      EXPORTING input  = lv_num
      IMPORTING output = ls_acc-saknr.

    ls_acc-acctype = to_upper( ls_raw-acctype ).
    ls_acc-xbilk   = COND #( WHEN ls_acc-acctype = 'X' OR ls_acc-acctype = 'C'
                             THEN 'X' ELSE space ).
    ls_acc-ktoks   = to_upper( ls_raw-ktoks ).
    ls_acc-txt20   = ls_raw-txt20_ko.
    ls_acc-txt50   = COND #( WHEN ls_raw-txt50_ko IS INITIAL
                             THEN ls_raw-txt20_ko ELSE ls_raw-txt50_ko ).
    ls_acc-mitkz   = to_upper( ls_raw-mitkz ).
    ls_acc-mwskz   = ls_raw-mwskz.
    ls_acc-fstag   = to_upper( ls_raw-fstag ).
    ls_acc-fkber   = to_upper( ls_raw-func_area ).
    ls_acc-xmitk   = COND #( WHEN ls_raw-xmitk IS NOT INITIAL THEN 'X' ELSE space ).
    ls_acc-xopvw   = COND #( WHEN ls_raw-xopvw IS NOT INITIAL THEN 'X' ELSE space ).
    ls_acc-xsalh   = COND #( WHEN ls_raw-xsalh IS NOT INITIAL THEN 'X' ELSE space ).
    ls_acc-xintb   = COND #( WHEN ls_raw-xintb IS NOT INITIAL THEN 'X' ELSE space ).
    ls_acc-xmwno   = COND #( WHEN ls_raw-xmwno IS NOT INITIAL THEN 'X' ELSE space ).
    ls_acc-xgkon   = COND #( WHEN ls_raw-xgkon IS NOT INITIAL THEN 'X' ELSE space ).

    "--- 정렬키 3자리 (예: 14 → 014) ---------------------------------
    IF ls_raw-zuawa IS NOT INITIAL.
      lv_tmp = ls_raw-zuawa.
      PERFORM lpad_zero USING lv_tmp 3 CHANGING ls_acc-zuawa.
    ENDIF.

    "--- 원가요소범주 2자리 (예: 1 → 01) ------------------------------
    IF ls_raw-katyp IS NOT INITIAL.
      lv_tmp = ls_raw-katyp.
      REPLACE ALL OCCURRENCES OF REGEX '[^0-9]' IN lv_tmp WITH ''.
      IF lv_tmp IS NOT INITIAL.
        PERFORM lpad_zero USING lv_tmp 2 CHANGING ls_acc-katyp.
      ENDIF.
    ENDIF.

    "--- 계정통화 : 공란이면 회사코드 통화 ----------------------------
    IF ls_raw-waers IS INITIAL.
      ls_acc-waers = lv_cwae.
    ELSE.
      ls_acc-waers = to_upper( ls_raw-waers ).
    ENDIF.

    APPEND ls_acc TO gt_acc.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& 마스터 존재 여부 확인
*&---------------------------------------------------------------------*
FORM check_master_exist.
  CHECK gt_acc IS NOT INITIAL.

  SELECT saknr FROM ska1
    INTO TABLE @DATA(lt_coa)
    FOR ALL ENTRIES IN @gt_acc
    WHERE ktopl = @p_ktopl AND saknr = @gt_acc-saknr.

  SELECT saknr FROM skb1
    INTO TABLE @DATA(lt_cc)
    FOR ALL ENTRIES IN @gt_acc
    WHERE bukrs = @p_bukrs AND saknr = @gt_acc-saknr.

  SORT lt_coa BY saknr.
  SORT lt_cc  BY saknr.

  LOOP AT gt_acc ASSIGNING FIELD-SYMBOL(<ls_a>).
    READ TABLE lt_coa TRANSPORTING NO FIELDS
         WITH KEY saknr = <ls_a>-saknr BINARY SEARCH.
    <ls_a>-exist_coa = COND #( WHEN sy-subrc = 0 THEN abap_true ELSE abap_false ).

    READ TABLE lt_cc TRANSPORTING NO FIELDS
         WITH KEY saknr = <ls_a>-saknr BINARY SEARCH.
    <ls_a>-exist_cc = COND #( WHEN sy-subrc = 0 THEN abap_true ELSE abap_false ).
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& 사전 검증 : 컨피그 존재 여부 + 논리 모순
*&---------------------------------------------------------------------*
FORM validate_data.
  DATA: ls_log  TYPE ty_log,
        lv_err  TYPE string,
        lv_land TYPE t001-land1,
        lv_kals TYPE t005-kalsm.

  " 계정그룹 (OBD4)
  SELECT ktoks FROM t077s INTO TABLE @DATA(lt_ktoks) WHERE ktopl = @p_ktopl.

  " 필드상태그룹 (OBC4) — T004F-BUKRS 필드는 '필드상태변형' 을 담는다.
  " 변형코드를 특정하지 않고 전체를 읽어 '어느 변형에도 없는' 경우만 경고한다.
  SELECT fstag FROM t004f INTO TABLE @DATA(lt_fstag).

  " 세금코드 (FTXP)
  SELECT SINGLE land1 FROM t001 INTO lv_land WHERE bukrs = p_bukrs.
  SELECT SINGLE kalsm FROM t005 INTO lv_kals WHERE land1 = lv_land.
  SELECT mwskz FROM t007a INTO TABLE @DATA(lt_mwskz) WHERE kalsm = @lv_kals.

  " 정렬키 (OB16)
  SELECT zuawa FROM tzun INTO TABLE @DATA(lt_zuawa).

  SORT: lt_ktoks BY ktoks, lt_fstag BY fstag, lt_mwskz BY mwskz, lt_zuawa BY zuawa.
  DELETE ADJACENT DUPLICATES FROM lt_fstag COMPARING fstag.
  DELETE ADJACENT DUPLICATES FROM lt_mwskz COMPARING mwskz.
  DELETE ADJACENT DUPLICATES FROM lt_zuawa COMPARING zuawa.

  LOOP AT gt_acc ASSIGNING FIELD-SYMBOL(<ls_a>).
    CLEAR lv_err.

    IF <ls_a>-txt20 IS INITIAL.
      lv_err = |{ lv_err }약식텍스트 누락; |.
    ENDIF.

    IF <ls_a>-acctype NA 'XPSNC'.
      lv_err = |{ lv_err }계정유형 '{ <ls_a>-acctype }' 부적합; |.
    ENDIF.

    READ TABLE lt_ktoks TRANSPORTING NO FIELDS
         WITH KEY ktoks = <ls_a>-ktoks BINARY SEARCH.
    IF sy-subrc <> 0.
      lv_err = |{ lv_err }계정그룹 { <ls_a>-ktoks } 미정의(OBD4); |.
    ENDIF.

    IF <ls_a>-fstag IS NOT INITIAL.
      READ TABLE lt_fstag TRANSPORTING NO FIELDS
           WITH KEY fstag = <ls_a>-fstag BINARY SEARCH.
      IF sy-subrc <> 0.
        lv_err = |{ lv_err }필드상태그룹 { <ls_a>-fstag } 미정의(OBC4); |.
      ENDIF.
    ELSEIF p_ccd = abap_true.
      lv_err = |{ lv_err }필드상태그룹 누락; |.
    ENDIF.

    IF <ls_a>-mwskz IS NOT INITIAL AND <ls_a>-mwskz NA '-+*<>'.
      READ TABLE lt_mwskz TRANSPORTING NO FIELDS
           WITH KEY mwskz = <ls_a>-mwskz BINARY SEARCH.
      IF sy-subrc <> 0.
        lv_err = |{ lv_err }세금코드 { <ls_a>-mwskz } 미정의(FTXP); |.
      ENDIF.
    ENDIF.

    IF <ls_a>-zuawa IS NOT INITIAL.
      READ TABLE lt_zuawa TRANSPORTING NO FIELDS
           WITH KEY zuawa = <ls_a>-zuawa BINARY SEARCH.
      IF sy-subrc <> 0.
        lv_err = |{ lv_err }정렬키 { <ls_a>-zuawa } 미정의(OB16); |.
      ENDIF.
    ENDIF.

    " 대사계정과 미결항목관리는 병행 불가 → 자동 해제
    IF <ls_a>-mitkz IS NOT INITIAL AND <ls_a>-xopvw = 'X'.
      CLEAR <ls_a>-xopvw.
      lv_err = |{ lv_err }대사계정+미결항목관리 모순 → 미결항목관리 해제; |.
    ENDIF.

    " 원가요소 정합성
    IF <ls_a>-acctype = 'P' AND <ls_a>-katyp IS INITIAL AND p_cate = abap_true.
      lv_err = |{ lv_err }1차원가요소(P)인데 원가요소범주 누락; |.
    ENDIF.
    IF <ls_a>-acctype = 'X' AND <ls_a>-katyp IS NOT INITIAL
       AND <ls_a>-katyp <> '90'.
      lv_err = |{ lv_err }대차계정에 원가요소범주 { <ls_a>-katyp } 부적합; |.
    ENDIF.
    IF <ls_a>-acctype = 'N' AND <ls_a>-katyp IS NOT INITIAL.
      lv_err = |{ lv_err }비영업손익(N)은 원가요소범주 불가; |.
    ENDIF.

    IF lv_err IS NOT INITIAL.
      CLEAR ls_log.
      ls_log-icon   = icon_led_yellow.
      ls_log-srcrow = <ls_a>-srcrow.
      ls_log-saknr  = <ls_a>-saknr.
      ls_log-txt20  = <ls_a>-txt20.
      ls_log-action = '검증'.
      ls_log-status = 'W'.
      ls_log-msgtxt = lv_err.
      APPEND ls_log TO gt_log.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& 업로드 실행
*&---------------------------------------------------------------------*
FORM process_upload.
  DATA: ls_log   TYPE ty_log,
        lv_cnt   TYPE i,
        lv_tot   TYPE i,
        lv_pct   TYPE i,
        lv_ptxt  TYPE string,
        lv_subrc TYPE sy-subrc,
        ls_opt   TYPE ctu_params.

  lv_tot = lines( gt_acc ).

  " CALL TRANSACTION 제어 파라미터
  "  DEFSIZE : 표준 화면크기 강제 — 탭스트립/서브스크린 화면의 BDC 실패를
  "            막는 가장 흔한 처방
  "  NOBINPT : SY-BINPT 를 끄면 화면이 대화형과 동일하게 그려진다
  CLEAR ls_opt.
  ls_opt-dismode  = p_mode.
  ls_opt-updmode  = 'S'.
  ls_opt-defsize  = p_defsz.
  ls_opt-nobinpt  = p_nobin.
  ls_opt-racommit = 'X'.

  IF p_sess = abap_true.
    CALL FUNCTION 'BDC_OPEN_GROUP'
      EXPORTING  client = sy-mandt
                 group  = p_group
                 keep   = 'X'
                 user   = sy-uname
      EXCEPTIONS OTHERS = 1.
    IF sy-subrc <> 0.
      MESSAGE '배치인풋 세션을 생성할 수 없습니다.' TYPE 'E'.
    ENDIF.
    gv_open = abap_true.
  ENDIF.

  LOOP AT gt_acc INTO DATA(ls_acc).
    CLEAR ls_log.
    ls_log-srcrow = ls_acc-srcrow.
    ls_log-saknr  = ls_acc-saknr.
    ls_log-txt20  = ls_acc-txt20.

    " 기존 계정 처리 판단
    IF ls_acc-exist_coa = abap_true AND p_chg = abap_false.
      ls_log-icon   = icon_led_inactive.
      ls_log-action = '스킵'.
      ls_log-status = 'I'.
      ls_log-msgtxt = '이미 존재하는 계정 (기존계정 변경 옵션 미선택)'.
      APPEND ls_log TO gt_log.
      CONTINUE.
    ENDIF.

    ls_log-action = COND #( WHEN ls_acc-exist_coa = abap_true
                            THEN '변경' ELSE '생성' ).

    PERFORM build_bdc USING ls_acc.

    "--- 배치인풋 세션 등록 -------------------------------------------
    IF p_sess = abap_true.
      CALL FUNCTION 'BDC_INSERT'
        EXPORTING  tcode     = gc_tcode
        TABLES     dynprotab = gt_bdc
        EXCEPTIONS OTHERS    = 1.
      IF sy-subrc = 0.
        ls_log-icon   = icon_led_green.
        ls_log-status = 'S'.
        ls_log-msgtxt = |세션 { p_group } 에 등록|.
      ELSE.
        ls_log-icon   = icon_led_red.
        ls_log-status = 'E'.
        ls_log-msgtxt = '세션 등록 실패'.
      ENDIF.
      APPEND ls_log TO gt_log.
      CONTINUE.
    ENDIF.

    "--- 즉시 실행 ----------------------------------------------------
    CLEAR gt_msg.
    CALL TRANSACTION gc_tcode USING gt_bdc
         OPTIONS FROM ls_opt
         MESSAGES INTO gt_msg.
    lv_subrc = sy-subrc.

    PERFORM collect_message USING lv_subrc CHANGING ls_log.
    APPEND ls_log TO gt_log.

    lv_cnt = lv_cnt + 1.
    IF lv_cnt MOD 20 = 0 AND lv_tot > 0.
      lv_pct  = lv_cnt * 100 / lv_tot.
      lv_ptxt = |COA 업로드 진행 { lv_cnt } / { lv_tot }|.
      CALL FUNCTION 'SAPGUI_PROGRESS_INDICATOR'
        EXPORTING percentage = lv_pct
                  text       = lv_ptxt.
    ENDIF.
  ENDLOOP.

  IF gv_open = abap_true.
    CALL FUNCTION 'BDC_CLOSE_GROUP' EXCEPTIONS OTHERS = 1.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& CALL TRANSACTION 결과 메시지 정리
*&---------------------------------------------------------------------*
FORM collect_message USING iv_subrc TYPE sy-subrc
                     CHANGING cs_log TYPE ty_log.
  DATA: lv_txt  TYPE string,
        lv_one  TYPE string,
        lv_err  TYPE abap_bool,
        ls_m    TYPE bdcmsgcoll.

  " 메시지는 유형을 가리지 않고 모두 모은다.
  " (E/A 만 보면 화면 시퀀스 오류 때 아무것도 안 남는다)
  LOOP AT gt_msg INTO ls_m.
    CLEAR lv_one.
    MESSAGE ID ls_m-msgid TYPE 'I' NUMBER ls_m-msgnr
            WITH ls_m-msgv1 ls_m-msgv2 ls_m-msgv3 ls_m-msgv4
            INTO lv_one.
    lv_txt = COND #( WHEN lv_txt IS INITIAL
                     THEN |{ ls_m-msgtyp }:{ ls_m-msgid }{ ls_m-msgnr } { lv_one }|
                     ELSE |{ lv_txt } / { ls_m-msgtyp }:{ ls_m-msgid }{ ls_m-msgnr } { lv_one }| ).
    IF ls_m-msgtyp = 'E' OR ls_m-msgtyp = 'A' OR ls_m-msgtyp = 'X'.
      lv_err = abap_true.
      IF cs_log-msgid IS INITIAL.
        cs_log-msgid = ls_m-msgid.
        cs_log-msgno = ls_m-msgnr.
      ENDIF.
    ENDIF.
  ENDLOOP.

  " 00 349 = '필드가 다이나프로에 없음' → 탭 전환 단계가 어긋났다는 뜻
  IF lv_txt CS '00349' OR lv_txt CS '349 Field'.
    lv_txt = |{ lv_txt } ※ 화면 흐름 불일치 → P_FLOW 를 바꿔 재시도|.
  ENDIF.

  IF iv_subrc = 0 AND lv_err = abap_false.
    cs_log-icon   = icon_led_green.
    cs_log-status = 'S'.
    cs_log-msgtxt = COND #( WHEN lv_txt IS INITIAL THEN '정상 처리' ELSE lv_txt ).
  ELSE.
    cs_log-icon   = icon_led_red.
    cs_log-status = 'E'.
    cs_log-action = '오류'.
    IF lv_txt IS INITIAL.
      " 메시지가 하나도 없다 = 트랜잭션이 화면 단계에서 끊겼다는 뜻.
      cs_log-msgtxt = |SUBRC={ iv_subrc } · SAP 메시지 없음 → 화면 시퀀스 불일치 | &&
                      |(P_FLOW 변경 또는 P_SESS=X 로 SM35 전경처리하여 확인)|.
    ELSE.
      cs_log-msgtxt = |SUBRC={ iv_subrc } · { lv_txt }|.
    ENDIF.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 첫 건의 BDC 데이터를 화면에 표시 (SHDB 레코딩과 육안 대조용)
*&---------------------------------------------------------------------*
FORM show_bdc_preview.
  DATA: lt_view TYPE STANDARD TABLE OF bdcdata,
        lv_ttl  TYPE lvc_title.

  READ TABLE gt_acc INTO DATA(ls_first) INDEX 1.
  CHECK sy-subrc = 0.

  PERFORM build_bdc USING ls_first.
  lt_view = gt_bdc.

  lv_ttl = |BDC 미리보기 — 계정 { ls_first-saknr } 유형 { ls_first-acctype } | &&
           |범주 { ls_first-katyp }|.

  TRY.
      cl_salv_table=>factory( IMPORTING r_salv_table = DATA(lo_v)
                              CHANGING  t_table      = lt_view ).
      lo_v->get_functions( )->set_all( ).
      lo_v->get_columns( )->set_optimize( abap_true ).
      lo_v->get_display_settings( )->set_list_header( lv_ttl ).
      lo_v->display( ).
    CATCH cx_root.
      LOOP AT lt_view INTO DATA(ls_v).
        WRITE: / ls_v-program, ls_v-dynpro, ls_v-dynbegin, ls_v-fnam, ls_v-fval.
      ENDLOOP.
  ENDTRY.
ENDFORM.

*&---------------------------------------------------------------------*
*& BDC 구성
*&---------------------------------------------------------------------*
FORM build_bdc USING is_acc TYPE ty_acc.
* SHDB 레코딩 2건 + FS00 화면 실측을 반영한 BDC 구성.
*
*  ★ 핵심 : BDC_SUBSCR 를 필드 '바로 앞'에 넣어야 서브스크린 필드가 반영된다.
*     원가요소범주(GLACCOUNT_SCREEN_CAREA-KATYP)는 통제데이터 탭의
*     서브스크린 2401AREA3 소속이라, 이 마커 없이 보내면 조용히 버려진다.
*     → "원가요소범주가 지정되지 않았습니다" 팝업의 원인.
*
*  필드 ↔ 서브스크린 배치
*    [유형/명칭]      2112AREA2 : 계정유형, 계정그룹
*                     2101AREA3 : 약식텍스트, 명칭
*    [통제데이터]     2201AREA1 : 계정통화, 세금범주, 세금없이전기, 대사계정유형
*                     2202AREA2 : 현지통화잔액, 미결항목관리, 정렬키
*                     2401AREA3 : 원가요소범주               ← 측정값
*    [생성/은행/이자] 2203AREA1 : 필드상태그룹, 자동전기만, 대사계정입력가능
*                     2204AREA2 : 현금흐름관련
  DATA lv_ok TYPE c LENGTH 20.

  CLEAR gt_bdc.

  "===== ① 초기화면 : 계정 + 회사코드 =================================
  lv_ok = COND #( WHEN is_acc-exist_coa = abap_true THEN p_okchg ELSE p_okcre ).
  PERFORM bdc_dynpro USING gc_prog gc_dynp.
  PERFORM bdc_field  USING 'BDC_OKCODE' lv_ok.
  PERFORM bdc_sub    USING gc_s_head.
  PERFORM bdc_field  USING 'BDC_CURSOR' gc_f_saknr.
  PERFORM bdc_field  USING gc_f_saknr is_acc-saknr.
  IF p_ccd = abap_true.
    PERFORM bdc_field USING gc_f_bukrs p_bukrs.
  ENDIF.
  PERFORM bdc_sub USING gc_s_tab.
  PERFORM bdc_sub USING gc_s_subsc.
  PERFORM bdc_sub USING gc_s_t1a1.
  PERFORM bdc_sub USING gc_s_t1a2.
  PERFORM bdc_sub USING gc_s_t1a3.
  PERFORM bdc_sub USING gc_s_t1a4.
  PERFORM bdc_sub USING gc_s_t1a5.
  PERFORM bdc_sub USING gc_s_a6.
  PERFORM bdc_sub USING gc_s_a7.

  "===== ② 유형/명칭 탭 ===============================================
  IF p_flow1 = abap_true.
    lv_ok = COND #( WHEN p_ccd = abap_true THEN gc_tab_ctrl ELSE gc_ok_save ).
  ELSE.
    lv_ok = gc_ok_gltyp.                     "계정유형 변경 이벤트
  ENDIF.
  PERFORM build_tab_type USING is_acc lv_ok.

  "===== ②-1 유형/명칭 재표시 (흐름2 전용) ============================
  IF p_flow2 = abap_true.
    lv_ok = COND #( WHEN p_ccd = abap_true THEN gc_tab_ctrl ELSE gc_ok_save ).
    PERFORM build_tab_type USING is_acc lv_ok.
  ENDIF.

  IF p_ccd = abap_false.
    RETURN.                        "계정과목표 레벨만 생성하고 종료
  ENDIF.

  "===== ③ 통제데이터 탭 ==============================================
  PERFORM bdc_dynpro USING gc_prog gc_dynp.
  PERFORM bdc_field  USING 'BDC_OKCODE' gc_tab_bank.
  PERFORM bdc_sub    USING gc_s_head.
  PERFORM bdc_sub    USING gc_s_tab.
  PERFORM bdc_sub    USING gc_s_subsc.
  " 회사코드 계정통제
  PERFORM bdc_sub   USING gc_s_t2a1.
  PERFORM bdc_field USING gc_f_waers is_acc-waers.
  PERFORM bdc_field USING gc_f_mwskz is_acc-mwskz.
  PERFORM bdc_field USING gc_f_xmwno is_acc-xmwno.
  PERFORM bdc_field USING gc_f_mitkz is_acc-mitkz.
  " 회사코드 계정관리
  PERFORM bdc_sub   USING gc_s_t2a2.
  PERFORM bdc_field USING gc_f_xsalh is_acc-xsalh.
  PERFORM bdc_field USING gc_f_xopvw is_acc-xopvw.
  PERFORM bdc_field USING gc_f_zuawa is_acc-zuawa.
  " 원가요소 — 반드시 이 서브스크린 마커 뒤에 와야 한다
  PERFORM bdc_sub   USING gc_s_t2a3.
  IF p_cate = abap_true AND is_acc-katyp IS NOT INITIAL.
    PERFORM bdc_field USING p_fkaty is_acc-katyp.
  ENDIF.
  PERFORM bdc_sub USING gc_s_t2a4.
  PERFORM bdc_sub USING gc_s_t2a5.
  PERFORM bdc_sub USING gc_s_a6.
  PERFORM bdc_sub USING gc_s_a7.

  "===== ④ 생성/은행/이자 탭 ==========================================
  lv_ok = COND #( WHEN p_flow2 = abap_true THEN gc_ok_enter ELSE gc_ok_save ).
  PERFORM build_tab_bank USING is_acc lv_ok.

  "===== ⑤ 저장 (흐름2 전용) ==========================================
  IF p_flow2 = abap_true.
    PERFORM build_tab_bank USING is_acc gc_ok_save.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 유형/명칭 탭 화면 1블록
*&---------------------------------------------------------------------*
FORM build_tab_type USING is_acc TYPE ty_acc iv_ok TYPE any.
  PERFORM bdc_dynpro USING gc_prog gc_dynp.
  PERFORM bdc_field  USING 'BDC_OKCODE' iv_ok.
  PERFORM bdc_sub    USING gc_s_head.
  PERFORM bdc_sub    USING gc_s_tab.
  PERFORM bdc_sub    USING gc_s_subsc.
  PERFORM bdc_sub    USING gc_s_t1a1.
  " 계정유형 / 계정그룹
  PERFORM bdc_sub   USING gc_s_t1a2.
  PERFORM bdc_field USING 'BDC_CURSOR' gc_f_ktoks.
  PERFORM bdc_field USING gc_f_type  is_acc-acctype.
  PERFORM bdc_field USING gc_f_ktoks is_acc-ktoks.
  " 텍스트
  PERFORM bdc_sub   USING gc_s_t1a3.
  PERFORM bdc_field USING gc_f_txt20 is_acc-txt20.
  PERFORM bdc_field USING gc_f_txt50 is_acc-txt50.
  PERFORM bdc_field USING gc_f_fkber is_acc-fkber.
  PERFORM bdc_sub USING gc_s_t1a4.
  PERFORM bdc_sub USING gc_s_t1a5.
  PERFORM bdc_sub USING gc_s_a6.
  PERFORM bdc_sub USING gc_s_a7.
ENDFORM.

*&---------------------------------------------------------------------*
*& 생성/은행/이자 탭 화면 1블록
*&---------------------------------------------------------------------*
FORM build_tab_bank USING is_acc TYPE ty_acc iv_ok TYPE any.
  PERFORM bdc_dynpro USING gc_prog gc_dynp.
  PERFORM bdc_field  USING 'BDC_OKCODE' iv_ok.
  PERFORM bdc_sub    USING gc_s_head.
  PERFORM bdc_sub    USING gc_s_tab.
  PERFORM bdc_sub    USING gc_s_subsc.
  " 회사코드 전표생성 통제 : 필드상태그룹 / 자동전기만 / 대사계정 입력가능
  PERFORM bdc_sub   USING gc_s_t3a1.
  PERFORM bdc_field USING 'BDC_CURSOR' gc_f_fstag.
  PERFORM bdc_field USING gc_f_fstag is_acc-fstag.
  PERFORM bdc_field USING gc_f_xintb is_acc-xintb.
  PERFORM bdc_field USING gc_f_xmitk is_acc-xmitk.
  " 은행/재무 상세 : 현금흐름 관련
  PERFORM bdc_sub   USING gc_s_t3a2.
  PERFORM bdc_field USING gc_f_xgkon is_acc-xgkon.
  PERFORM bdc_sub USING gc_s_t3a3.
  PERFORM bdc_sub USING gc_s_a4a.
  PERFORM bdc_sub USING gc_s_a5a.
  PERFORM bdc_sub USING gc_s_a6.
  PERFORM bdc_sub USING gc_s_a7.
ENDFORM.

*&---------------------------------------------------------------------*
*& BDC_SUBSCR 1건 (P_SUBS = X 일 때만)
*&---------------------------------------------------------------------*
FORM bdc_sub USING iv_area TYPE any.
  CHECK p_subs = abap_true.
  PERFORM bdc_field USING 'BDC_SUBSCR' iv_area.
ENDFORM.

FORM bdc_dynpro USING iv_prog TYPE any iv_dynp TYPE any.
  DATA ls_bdc TYPE bdcdata.
  CLEAR ls_bdc.
  ls_bdc-program  = iv_prog.
  ls_bdc-dynpro   = iv_dynp.
  ls_bdc-dynbegin = 'X'.
  APPEND ls_bdc TO gt_bdc.
ENDFORM.

FORM bdc_field USING iv_fnam TYPE any iv_fval TYPE any.
  DATA ls_bdc TYPE bdcdata.
  CHECK iv_fval IS NOT INITIAL.
  CLEAR ls_bdc.
  ls_bdc-fnam = iv_fnam.
  ls_bdc-fval = iv_fval.
  APPEND ls_bdc TO gt_bdc.
ENDFORM.

*&---------------------------------------------------------------------*
*& 결과 ALV
*&---------------------------------------------------------------------*
FORM display_log.
  DATA: lv_s    TYPE i,
        lv_e    TYPE i,
        lv_i    TYPE i,
        lv_w    TYPE i,
        lv_head TYPE string,
        ls_log  TYPE ty_log.

  " 테스트런이면 검증을 통과한 건도 '예정' 으로 표시
  IF p_test = abap_true.
    LOOP AT gt_acc INTO DATA(ls_a).
      READ TABLE gt_log TRANSPORTING NO FIELDS WITH KEY saknr = ls_a-saknr.
      CHECK sy-subrc <> 0.
      CLEAR ls_log.
      ls_log-icon   = icon_led_green.
      ls_log-srcrow = ls_a-srcrow.
      ls_log-saknr  = ls_a-saknr.
      ls_log-txt20  = ls_a-txt20.
      ls_log-action = COND #( WHEN ls_a-exist_coa = abap_true
                              THEN '변경예정' ELSE '생성예정' ).
      ls_log-status = 'S'.
      ls_log-msgtxt = |유형={ ls_a-acctype } 그룹={ ls_a-ktoks } | &&
                      |FSTAG={ ls_a-fstag } 범주={ ls_a-katyp } | &&
                      |통화={ ls_a-waers }|.
      APPEND ls_log TO gt_log.
    ENDLOOP.
  ENDIF.

  SORT gt_log BY srcrow.

  LOOP AT gt_log INTO ls_log.
    CASE ls_log-status.
      WHEN 'S'. lv_s = lv_s + 1.
      WHEN 'E'. lv_e = lv_e + 1.
      WHEN 'W'. lv_w = lv_w + 1.
      WHEN 'I'. lv_i = lv_i + 1.
    ENDCASE.
  ENDLOOP.

  lv_head = |{ COND string( WHEN p_test = abap_true
                            THEN '[테스트런] ' ELSE '[실행] ' ) }| &&
            |COA={ p_ktopl } 회사코드={ p_bukrs } / | &&
            |대상 { lines( gt_acc ) }건 · 성공 { lv_s } · 경고 { lv_w } · | &&
            |오류 { lv_e } · 스킵 { lv_i }|.

  TRY.
      cl_salv_table=>factory( IMPORTING r_salv_table = DATA(lo_alv)
                              CHANGING  t_table      = gt_log ).
      lo_alv->get_functions( )->set_all( ).
      lo_alv->get_columns( )->set_optimize( abap_true ).

      DATA(lo_cols) = lo_alv->get_columns( ).
      TRY.
          lo_cols->get_column( 'ICON'   )->set_short_text( '상태' ).
          lo_cols->get_column( 'SRCROW' )->set_short_text( '원본행' ).
          lo_cols->get_column( 'SAKNR'  )->set_short_text( '계정' ).
          lo_cols->get_column( 'TXT20'  )->set_medium_text( '계정명' ).
          lo_cols->get_column( 'ACTION' )->set_short_text( '처리' ).
          lo_cols->get_column( 'MSGTXT' )->set_medium_text( '메시지' ).
          lo_cols->get_column( 'STATUS' )->set_technical( abap_true ).
        CATCH cx_salv_not_found.
      ENDTRY.

      lo_alv->get_display_settings( )->set_list_header( CONV lvc_title( lv_head ) ).
      lo_alv->display( ).
    CATCH cx_salv_msg INTO DATA(lx_salv).
      DATA(lv_salv_msg) = lx_salv->get_text( ).
      MESSAGE lv_salv_msg TYPE 'S' DISPLAY LIKE 'E'.
  ENDTRY.
ENDFORM.
