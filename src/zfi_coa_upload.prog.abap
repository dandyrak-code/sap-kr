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
* Checkbox input: X/1/Y/YES/TRUE = set; 0/N/NO/FALSE = clear.
* Blank checkbox = preserve existing value (new account: SAP default).
* Blank optional text/control fields = preserve. English text is not written.
* Company-code extension does not change shared COA fields.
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
         srcrow    TYPE i,         " 원본 파일 행 (컬럼 매핑 제외)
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
         invalid   TYPE abap_bool,
         errors    TYPE string,
         notes     TYPE string,
         action    TYPE c LENGTH 10,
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
         msgtxt TYPE string,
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
DATA: title_b1 TYPE c LENGTH 50, title_b2 TYPE c LENGTH 50,
      title_b3 TYPE c LENGTH 50, title_b4 TYPE c LENGTH 50,
      input_note TYPE c LENGTH 79.

*&---------------------------------------------------------------------*
*& 4. 선택화면
*&---------------------------------------------------------------------*
DATA: lbl01 TYPE c LENGTH 32,
      lbl02 TYPE c LENGTH 32,
      lbl03 TYPE c LENGTH 32,
      lbl04 TYPE c LENGTH 32,
      lbl05 TYPE c LENGTH 32,
      lbl06 TYPE c LENGTH 32,
      lbl07 TYPE c LENGTH 32,
      lbl08 TYPE c LENGTH 32,
      lbl09 TYPE c LENGTH 32,
      lbl10 TYPE c LENGTH 32,
      lbl11 TYPE c LENGTH 32,
      lbl12 TYPE c LENGTH 32,
      lbl13 TYPE c LENGTH 32,
      lbl14 TYPE c LENGTH 32,
      lbl15 TYPE c LENGTH 32,
      lbl16 TYPE c LENGTH 32,
      lbl17 TYPE c LENGTH 32,
      lbl18 TYPE c LENGTH 32,
      lbl19 TYPE c LENGTH 32,
      lbl20 TYPE c LENGTH 32,
      lbl21 TYPE c LENGTH 32,
      lbl22 TYPE c LENGTH 32,
      lbl23 TYPE c LENGTH 32.
SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE title_b1.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl01 FOR FIELD p_file.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_file TYPE rlgrap-filename LOWER CASE OBLIGATORY.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl02 FOR FIELD p_sheet.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_sheet TYPE i DEFAULT 1.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl03 FOR FIELD p_head.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_head TYPE i DEFAULT 2.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b1.
SELECTION-SCREEN BEGIN OF BLOCK b2 WITH FRAME TITLE title_b2.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl04 FOR FIELD p_ktopl.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_ktopl TYPE ska1-ktopl OBLIGATORY.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl05 FOR FIELD p_bukrs.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_bukrs TYPE skb1-bukrs OBLIGATORY.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b2.
SELECTION-SCREEN BEGIN OF BLOCK b3 WITH FRAME TITLE title_b3.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl06 FOR FIELD p_test.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_test TYPE abap_bool AS CHECKBOX DEFAULT 'X'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl07 FOR FIELD p_chg.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_chg TYPE abap_bool AS CHECKBOX DEFAULT ' '.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl08 FOR FIELD p_ccd.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_ccd TYPE abap_bool AS CHECKBOX DEFAULT 'X'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl09 FOR FIELD p_cate.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_cate TYPE abap_bool AS CHECKBOX DEFAULT 'X'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl10 FOR FIELD p_max.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_max TYPE i DEFAULT 0.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl11 FOR FIELD p_mode.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_mode TYPE ctu_mode DEFAULT 'N'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl12 FOR FIELD p_sess.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_sess TYPE abap_bool AS CHECKBOX DEFAULT ' '.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl13 FOR FIELD p_group.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_group TYPE apqi-groupid DEFAULT 'ZCOA_UPLOAD'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl14 FOR FIELD p_dbg.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_dbg TYPE abap_bool AS CHECKBOX DEFAULT ' '.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl15 FOR FIELD p_defsz.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_defsz TYPE abap_bool AS CHECKBOX DEFAULT 'X'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl16 FOR FIELD p_nobin.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_nobin TYPE abap_bool AS CHECKBOX DEFAULT ' '.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b3.
SELECTION-SCREEN BEGIN OF BLOCK b4 WITH FRAME TITLE title_b4.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl17 FOR FIELD p_okcre.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_okcre TYPE c LENGTH 20 DEFAULT '=ACC_CRE'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl18 FOR FIELD p_okchg.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_okchg TYPE c LENGTH 20 DEFAULT '=ACC_CHA'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl19 FOR FIELD p_fkaty.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_fkaty TYPE c LENGTH 40 DEFAULT 'GLACCOUNT_SCREEN_CAREA-KATYP'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl20 FOR FIELD p_subs.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_subs TYPE abap_bool AS CHECKBOX DEFAULT 'X'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl21 FOR FIELD p_flow2.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_flow2 RADIOBUTTON GROUP fl DEFAULT 'X'.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl22 FOR FIELD p_flow3.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_flow3 RADIOBUTTON GROUP fl.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(32) lbl23 FOR FIELD p_flow1.
SELECTION-SCREEN POSITION 35.
PARAMETERS p_flow1 RADIOBUTTON GROUP fl.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b4.

SELECTION-SCREEN COMMENT /1(79) input_note.

INITIALIZATION.
  input_note = '계정명: 로그인 언어로 저장 (영문 열 미반영). 체크박스 공란=유지, 0/N=해제'.
  title_b1 = '파일 입력'.
  title_b2 = '대상 조직'.
  title_b3 = '실행 및 진단 옵션'.
  title_b4 = '고급 BDC 설정 (기본값 권장)'.
  lbl01 = '업로드 파일'.
  lbl02 = '엑셀 시트 번호'.
  lbl03 = '헤더 행 수'.
  lbl04 = '계정과목표'.
  lbl05 = '회사코드'.
  lbl06 = '테스트 실행 (저장 안 함)'.
  lbl07 = '기존 계정 변경 허용'.
  lbl08 = '회사코드 데이터 포함'.
  lbl09 = '원가요소범주 반영'.
  lbl10 = '최대 처리 건수 (0=전체)'.
  lbl11 = '화면 모드 (N/E/A)'.
  lbl12 = 'SM35 세션 등록'.
  lbl13 = '세션 이름'.
  lbl14 = '첫 처리 대상 BDC 미리보기'.
  lbl15 = '표준 화면 크기 사용'.
  lbl16 = '배치입력 상태 억제 (진단)'.
  lbl17 = '생성/확장 실행 코드'.
  lbl18 = '기존 계정 변경 실행 코드'.
  lbl19 = '원가요소범주 화면 필드'.
  lbl20 = '서브스크린 정보 전송'.
  lbl21 = '기본 흐름 (유형 확인 포함)'.
  lbl22 = '진단 흐름 3 (사용 제한)'.
  lbl23 = '대체 흐름 (유형 확인 생략)'.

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
  PERFORM plan_actions.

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
  IF sy-batch = abap_true.
    MESSAGE 'PC 파일 입력은 백그라운드 실행을 지원하지 않습니다.' TYPE 'E'.
  ENDIF.
  IF p_sheet < 1 OR p_head < 0 OR p_max < 0.
    MESSAGE '시트는 1 이상, 헤더/최대건수는 0 이상이어야 합니다.' TYPE 'E'.
  ENDIF.
  IF p_mode <> 'N' AND p_mode <> 'E' AND p_mode <> 'A'.
    MESSAGE '화면 모드는 N, E, A 중 하나를 입력하세요.' TYPE 'E'.
  ENDIF.
  IF p_sess = abap_true AND p_group IS INITIAL.
    MESSAGE '세션 이름을 입력하세요.' TYPE 'E'.
  ENDIF.
  IF p_flow3 = abap_true.
    MESSAGE '흐름 3은 탭 이동이 불완전합니다. 기본 흐름을 사용하세요.' TYPE 'E'.
  ENDIF.
  IF p_okcre IS INITIAL OR p_okchg IS INITIAL OR
     ( p_cate = abap_true AND p_fkaty IS INITIAL ).
    MESSAGE 'BDC 실행 코드 및 범주 필드명을 확인하세요.' TYPE 'E'.
  ENDIF.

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

  IF lv_name CP '*.xls'.
    MESSAGE 'XLS는 지원하지 않습니다. XLSX로 다시 저장하세요.' TYPE 'E'.
  ELSEIF lv_name CP '*.xlsx'.
    PERFORM read_xlsx.
  ELSEIF lv_name CP '*.txt'.
    PERFORM read_txt.
  ELSE.
    MESSAGE 'XLSX 또는 TAB 구분 TXT 파일을 선택하세요.' TYPE 'E'.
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

    DATA(lv_excel_row) = sy-tabix + 1.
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

    IF ls_raw IS NOT INITIAL.
      ls_raw-srcrow = lv_excel_row.
      APPEND ls_raw TO gt_raw.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& TAB 구분 텍스트 읽기 (백업 경로 : 엑셀 파싱 불가 시)
*&---------------------------------------------------------------------*
FORM read_txt.
  DATA: lt_lines TYPE STANDARD TABLE OF string,
        lt_cells TYPE STANDARD TABLE OF string,
        ls_r TYPE ty_raw,
        lv_row TYPE i.
  FIELD-SYMBOLS <cell> TYPE any.
  cl_gui_frontend_services=>gui_upload(
    EXPORTING filename = CONV string( p_file ) filetype = 'ASC'
    CHANGING data_tab = lt_lines
    EXCEPTIONS OTHERS = 1 ).
  IF sy-subrc <> 0.
    MESSAGE '텍스트 파일을 읽을 수 없습니다.' TYPE 'E'.
  ENDIF.
  LOOP AT lt_lines INTO DATA(lv_line).
    lv_row = sy-tabix.
    CHECK lv_row > p_head AND lv_line IS NOT INITIAL.
    CLEAR: ls_r, lt_cells.
    SPLIT lv_line AT cl_abap_char_utilities=>horizontal_tab INTO TABLE lt_cells.
    IF lines( lt_cells ) > 21.
      MESSAGE 'TXT 파일은 21개 컬럼이어야 합니다. 구분자를 확인하세요.' TYPE 'E'.
    ENDIF.
    LOOP AT lt_cells INTO DATA(lv_cell).
      ASSIGN COMPONENT sy-tabix OF STRUCTURE ls_r TO <cell>.
      IF <cell> IS ASSIGNED.
        <cell> = lv_cell.
      ENDIF.
      UNASSIGN <cell>.
    ENDLOOP.
    IF ls_r IS NOT INITIAL.
      ls_r-srcrow = lv_row.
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
        lv_tmp  TYPE string.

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
    ls_acc-srcrow = ls_raw-srcrow.
    PERFORM validate_raw USING ls_raw CHANGING ls_acc-errors.
    IF ls_raw-txt20_en IS NOT INITIAL OR ls_raw-txt50_en IS NOT INITIAL.
      ls_acc-notes = '영문 텍스트 컬럼 미반영 (로그인 언어 텍스트만 저장)'.
    ENDIF.

    " Preserve the exact input; reject invalid values before BDC.
    lv_num = ls_raw-saknr.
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
    PERFORM parse_checkbox USING ls_raw-xmitk
      CHANGING ls_acc-xmitk ls_acc-errors.
    PERFORM parse_checkbox USING ls_raw-xopvw
      CHANGING ls_acc-xopvw ls_acc-errors.
    PERFORM parse_checkbox USING ls_raw-xsalh
      CHANGING ls_acc-xsalh ls_acc-errors.
    PERFORM parse_checkbox USING ls_raw-xintb
      CHANGING ls_acc-xintb ls_acc-errors.
    PERFORM parse_checkbox USING ls_raw-xmwno
      CHANGING ls_acc-xmwno ls_acc-errors.
    PERFORM parse_checkbox USING ls_raw-xgkon
      CHANGING ls_acc-xgkon ls_acc-errors.

    "--- 정렬키 3자리 (예: 14 → 014) ---------------------------------
    IF ls_raw-zuawa IS NOT INITIAL.
      lv_tmp = ls_raw-zuawa.
      PERFORM lpad_zero USING lv_tmp 3 CHANGING ls_acc-zuawa.
    ENDIF.

    "--- 원가요소범주 2자리 (예: 1 → 01) ------------------------------
    IF ls_raw-katyp IS NOT INITIAL.
      lv_tmp = ls_raw-katyp.
      IF lv_tmp IS NOT INITIAL.
        PERFORM lpad_zero USING lv_tmp 2 CHANGING ls_acc-katyp.
      ENDIF.
    ENDIF.

    "--- 계정통화 : 공란이면 회사코드 통화 ----------------------------
    IF ls_raw-waers IS INITIAL.
      CLEAR ls_acc-waers. "Blank preserves existing currency; default for new CC later
    ELSE.
      ls_acc-waers = to_upper( ls_raw-waers ).
    ENDIF.

    ls_acc-invalid = xsdbool( ls_acc-errors IS NOT INITIAL ).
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
    IF <ls_a>-waers IS INITIAL AND <ls_a>-exist_cc = abap_false.
      SELECT SINGLE waers FROM t001 INTO <ls_a>-waers WHERE bukrs = p_bukrs.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& 사전 검증 : 컨피그 존재 여부 + 논리 모순
*&---------------------------------------------------------------------*
FORM validate_data.
  DATA: ls_log  TYPE ty_log,
        lv_err  TYPE string,
        lv_land TYPE t001-land1,
        lv_kals TYPE t005-kalsm,
        lv_fstva TYPE t001-fstva.

  " 계정그룹 (OBD4)
  SELECT ktoks FROM t077s INTO TABLE @DATA(lt_ktoks) WHERE ktopl = @p_ktopl.

  " 필드상태그룹 (OBC4) — T004F-BUKRS 필드는 '필드상태변형' 을 담는다.
  " 대상 회사코드의 필드상태변형으로 제한한다.
  SELECT SINGLE fstva FROM t001 INTO lv_fstva WHERE bukrs = p_bukrs.
  SELECT fstag FROM t004f INTO TABLE @DATA(lt_fstag) WHERE bukrs = @lv_fstva.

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
    lv_err = <ls_a>-errors.

    DATA(lv_duplicates) = 0.
    LOOP AT gt_acc TRANSPORTING NO FIELDS WHERE saknr = <ls_a>-saknr.
      lv_duplicates = lv_duplicates + 1.
    ENDLOOP.
    IF lv_duplicates > 1.
      lv_err = |{ lv_err }파일 내 중복 계정; |.
    ENDIF.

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

    IF p_ccd = abap_true.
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

    " 모순은 사용자 수정 대상으로 반환하며 값을 임의 변경하지 않는다.
    IF <ls_a>-mitkz IS NOT INITIAL AND <ls_a>-xopvw = 'X'.

      lv_err = |{ lv_err }대사계정+미결항목관리 모순 (입력 수정 필요); |.
    ENDIF.

    ENDIF. "Company-code validations

    " 원가요소 정합성
    IF ( <ls_a>-acctype = 'P' OR <ls_a>-acctype = 'S' ) AND <ls_a>-katyp IS INITIAL AND p_cate = abap_true
       AND p_ccd = abap_true AND <ls_a>-exist_cc = abap_false.
      lv_err = |{ lv_err }원가요소(P/S)인데 원가요소범주 누락; |.
    ENDIF.
    IF <ls_a>-acctype = 'X' AND <ls_a>-katyp IS NOT INITIAL
       AND <ls_a>-katyp <> '90'.
      lv_err = |{ lv_err }대차계정에 원가요소범주 { <ls_a>-katyp } 부적합; |.
    ENDIF.
    IF <ls_a>-acctype = 'N' AND <ls_a>-katyp IS NOT INITIAL.
      lv_err = |{ lv_err }비영업손익(N)은 원가요소범주 불가; |.
    ENDIF.

    IF p_ccd = abap_false AND <ls_a>-exist_coa = abap_false
       AND ( <ls_a>-acctype = 'P' OR <ls_a>-acctype = 'S' ).
      lv_err = |{ lv_err }P/S 신규생성은 회사코드 및 원가요소범주 반영 필요; |.
    ENDIF.
    IF lv_err IS NOT INITIAL.
      CLEAR ls_log.
      <ls_a>-invalid = abap_true.
      <ls_a>-errors = lv_err.
      ls_log-icon   = icon_led_red.
      ls_log-srcrow = <ls_a>-srcrow.
      ls_log-saknr  = <ls_a>-saknr.
      ls_log-txt20  = <ls_a>-txt20.
      ls_log-action = '검증'.
      ls_log-status = 'E'.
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

    CHECK ls_acc-invalid = abap_false.
    IF ls_acc-action = '스킵'.
      ls_log-icon = icon_led_inactive.
      ls_log-action = '스킵'.
      ls_log-status = 'I'.
      ls_log-msgtxt = '기존 계정 변경 미선택 또는 회사코드 확장 대상 아님'.
      APPEND ls_log TO gt_log.
      CONTINUE.
    ENDIF.
    ls_log-action = ls_acc-action.

    PERFORM build_bdc USING ls_acc.

    "--- 배치인풋 세션 등록 -------------------------------------------
    IF p_sess = abap_true.
      CALL FUNCTION 'BDC_INSERT'
        EXPORTING  tcode     = gc_tcode
        TABLES     dynprotab = gt_bdc
        EXCEPTIONS OTHERS    = 1.
      IF sy-subrc = 0.
        ls_log-icon   = icon_led_green.
        ls_log-status = 'I'.
        ls_log-action = '세션등록'.
        ls_log-msgtxt = |저장 전: SM35 세션 { p_group } 에 등록|.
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
    CALL TRANSACTION gc_tcode WITH AUTHORITY-CHECK USING gt_bdc
         OPTIONS FROM ls_opt
         MESSAGES INTO gt_msg.
    lv_subrc = sy-subrc.

    PERFORM collect_message USING lv_subrc CHANGING ls_log.
    PERFORM verify_saved USING ls_acc CHANGING ls_log.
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
    IF sy-subrc <> 0.
      MESSAGE '세션 닫기 실패. SM35에서 세션 상태를 확인하세요.' TYPE 'S' DISPLAY LIKE 'E'.
    ENDIF.
    CLEAR gv_open.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& CALL TRANSACTION 결과 메시지 정리
*&---------------------------------------------------------------------*
FORM compare_saved USING iv_actual TYPE any iv_expected TYPE any
                         iv_label TYPE any iv_checkbox TYPE abap_bool
                   CHANGING cv_diff TYPE string.
  IF iv_checkbox = abap_true.
    CHECK iv_expected <> '-'.
  ELSE.
    CHECK iv_expected IS NOT INITIAL.
  ENDIF.
  IF iv_actual <> iv_expected.
    cv_diff = |{ cv_diff }{ iv_label } 값 불일치; |.
  ENDIF.
ENDFORM.

FORM verify_saved USING is_acc TYPE ty_acc CHANGING cs_log TYPE ty_log.
  DATA: ls_coa TYPE ska1, ls_cc TYPE skb1, ls_text TYPE skat,
        lv_diff TYPE string, lv_coa_found TYPE abap_bool,
        lv_cc_found TYPE abap_bool, lv_kokrs TYPE tka02-kokrs,
        lv_katyp TYPE cskb-katyp.
  FIELD-SYMBOLS <coa_value> TYPE any.
  SELECT SINGLE * FROM ska1 BYPASSING BUFFER INTO ls_coa
    WHERE ktopl = p_ktopl AND saknr = is_acc-saknr.
  lv_coa_found = xsdbool( sy-subrc = 0 ).
  IF lv_coa_found = abap_false.
    cs_log-icon = icon_led_red.
    cs_log-status = 'E'.
    cs_log-msgtxt = |저장 확인 실패: SKA1 계정 없음 / { cs_log-msgtxt }|.
    RETURN.
  ENDIF.
  IF is_acc-action <> '확장'.
    PERFORM compare_saved USING ls_coa-ktoks is_acc-ktoks
      '계정그룹' abap_false CHANGING lv_diff.
    ASSIGN COMPONENT 'GLACCOUNT_TYPE' OF STRUCTURE ls_coa TO <coa_value>.
    IF <coa_value> IS ASSIGNED.
      PERFORM compare_saved USING <coa_value> is_acc-acctype
        '계정유형' abap_false CHANGING lv_diff.
    ELSE.
      lv_diff = |{ lv_diff }계정유형 저장 검증 불가; |.
    ENDIF.
    UNASSIGN <coa_value>.
    IF is_acc-fkber IS NOT INITIAL.
      ASSIGN COMPONENT 'FUNC_AREA' OF STRUCTURE ls_coa TO <coa_value>.
      IF <coa_value> IS ASSIGNED.
        PERFORM compare_saved USING <coa_value> is_acc-fkber
          '기능영역' abap_false CHANGING lv_diff.
      ELSE.
        lv_diff = |{ lv_diff }기능영역 저장 검증 불가; |.
      ENDIF.
      UNASSIGN <coa_value>.
    ENDIF.
    SELECT SINGLE * FROM skat BYPASSING BUFFER INTO ls_text
      WHERE ktopl = p_ktopl AND saknr = is_acc-saknr AND spras = sy-langu.
    PERFORM compare_saved USING ls_text-txt20 is_acc-txt20
      '로그인 언어 약식명' abap_false CHANGING lv_diff.
    PERFORM compare_saved USING ls_text-txt50 is_acc-txt50
      '로그인 언어 계정명' abap_false CHANGING lv_diff.
  ENDIF.
  IF p_ccd = abap_true.
    SELECT SINGLE * FROM skb1 BYPASSING BUFFER INTO ls_cc
      WHERE bukrs = p_bukrs AND saknr = is_acc-saknr.
    lv_cc_found = xsdbool( sy-subrc = 0 ).
    IF lv_cc_found = abap_false.
      lv_diff = |{ lv_diff }회사코드 확장 미완료; |.
    ELSE.
      PERFORM compare_saved USING ls_cc-waers is_acc-waers
        '계정통화' abap_false CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-mitkz is_acc-mitkz
        '대사계정유형' abap_false CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-zuawa is_acc-zuawa
        '정렬키' abap_false CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-fstag is_acc-fstag
        '필드상태그룹' abap_false CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-mwskz is_acc-mwskz
        '세금범주' abap_false CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-xmitk is_acc-xmitk
        '대사계정입력' abap_true CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-xopvw is_acc-xopvw
        '미결항목관리' abap_true CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-xsalh is_acc-xsalh
        '현지통화잔액' abap_true CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-xintb is_acc-xintb
        '자동전기만' abap_true CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-xmwno is_acc-xmwno
        '세금없이전기' abap_true CHANGING lv_diff.
      PERFORM compare_saved USING ls_cc-xgkon is_acc-xgkon
        '현금흐름' abap_true CHANGING lv_diff.
    ENDIF.
    IF p_cate = abap_true AND is_acc-katyp IS NOT INITIAL.
      SELECT SINGLE kokrs FROM tka02 INTO lv_kokrs
        WHERE bukrs = p_bukrs AND gsber = space.
      IF sy-subrc = 0.
        SELECT SINGLE katyp FROM cskb BYPASSING BUFFER INTO lv_katyp
          WHERE kokrs = lv_kokrs AND kstar = is_acc-saknr
            AND datab <= sy-datum AND datbi >= sy-datum.
        PERFORM compare_saved USING lv_katyp is_acc-katyp
          '원가요소범주' abap_false CHANGING lv_diff.
      ELSE.
        lv_diff = |{ lv_diff }관리회계영역 확인 불가: 원가요소범주 재확인 필요; |.
      ENDIF.
    ENDIF.
  ENDIF.
  IF lv_diff IS NOT INITIAL.
    cs_log-icon = icon_led_yellow.
    cs_log-status = 'W'.
    cs_log-msgtxt = |계정 존재, 반영값 확인 필요: { lv_diff } / { cs_log-msgtxt }|.
  ELSEIF cs_log-status = 'E'.
    cs_log-icon = icon_led_yellow.
    cs_log-status = 'W'.
    cs_log-msgtxt = |저장값 일치, BDC 오류 메시지 확인 필요 / { cs_log-msgtxt }|.
  ELSE.
    cs_log-msgtxt = |저장값 확인 완료 / { cs_log-msgtxt }|.
  ENDIF.
  IF is_acc-notes IS NOT INITIAL.
    cs_log-icon = icon_led_yellow.
    cs_log-status = 'W'.
    cs_log-msgtxt = |{ cs_log-msgtxt } / { is_acc-notes }|.
  ENDIF.
ENDFORM.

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

  LOOP AT gt_acc INTO DATA(ls_first) WHERE invalid = abap_false.
    IF ls_first-action <> '스킵'.
      EXIT.
    ENDIF.
  ENDLOOP.
  CHECK ls_first IS NOT INITIAL AND ls_first-invalid = abap_false
        AND ls_first-action <> '스킵'.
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
  lv_ok = COND #( WHEN is_acc-action = '변경' THEN p_okchg ELSE p_okcre ).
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
  PERFORM bdc_checkbox USING gc_f_xmwno is_acc-xmwno.
  PERFORM bdc_field USING gc_f_mitkz is_acc-mitkz.
  " 회사코드 계정관리
  PERFORM bdc_sub   USING gc_s_t2a2.
  PERFORM bdc_checkbox USING gc_f_xsalh is_acc-xsalh.
  PERFORM bdc_checkbox USING gc_f_xopvw is_acc-xopvw.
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
  IF is_acc-action <> '확장'.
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
  ENDIF.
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
  PERFORM bdc_checkbox USING gc_f_xintb is_acc-xintb.
  PERFORM bdc_checkbox USING gc_f_xmitk is_acc-xmitk.
  " 은행/재무 상세 : 현금흐름 관련
  PERFORM bdc_sub   USING gc_s_t3a2.
  PERFORM bdc_checkbox USING gc_f_xgkon is_acc-xgkon.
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


FORM bdc_checkbox USING iv_name TYPE any iv_value TYPE any.
  DATA ls_bdc TYPE bdcdata.
  CHECK iv_value <> '-'. "Blank source = keep existing/default
  ls_bdc-fnam = iv_name.
  ls_bdc-fval = iv_value. "Space is deliberately sent to clear a checkbox
  APPEND ls_bdc TO gt_bdc.
ENDFORM.

FORM parse_checkbox USING iv_value TYPE string
                    CHANGING cv_flag TYPE c cv_errors TYPE string.
  DATA(lv_value) = to_upper( iv_value ).
  CASE lv_value.
    WHEN ''. cv_flag = '-'.
    WHEN 'X' OR '1' OR 'Y' OR 'YES' OR 'TRUE'. cv_flag = 'X'.
    WHEN '0' OR 'N' OR 'NO' OR 'FALSE'. CLEAR cv_flag.
    WHEN OTHERS.
      cv_errors = |{ cv_errors }체크박스 값 '{ iv_value }' 부적합; |.
  ENDCASE.
ENDFORM.

FORM validate_raw USING is_raw TYPE ty_raw CHANGING cv_errors TYPE string.
  DATA: lv_len TYPE i, lv_max TYPE i.
  FIELD-SYMBOLS <value> TYPE any.
  IF is_raw-saknr IS INITIAL OR strlen( is_raw-saknr ) > 10
     OR is_raw-saknr CN '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'.
    cv_errors = |{ cv_errors }계정번호 형식/길이 오류 (영문/숫자 최대 10자리); |.
  ENDIF.
  DO 21 TIMES.
    ASSIGN COMPONENT sy-index OF STRUCTURE is_raw TO <value>.
    CASE sy-index.
      WHEN 1. lv_max = 10.
      WHEN 2 OR 8. lv_max = 1.
      WHEN 3 OR 12. lv_max = 4.
      WHEN 4 OR 6. lv_max = 20.
      WHEN 5 OR 7. lv_max = 50.
      WHEN 11. lv_max = 3.
      WHEN 15 OR 17. lv_max = 2.
      WHEN 19. lv_max = 16.
      WHEN 21. lv_max = 5.
      WHEN OTHERS. lv_max = 0.
    ENDCASE.
    lv_len = strlen( <value> ).
    IF lv_max > 0 AND lv_len > lv_max.
      cv_errors = |{ cv_errors }컬럼 { sy-index } 길이 초과 (최대 { lv_max }); |.
    ENDIF.
    UNASSIGN <value>.
  ENDDO.
  IF is_raw-katyp IS NOT INITIAL AND is_raw-katyp CN '0123456789'.
    cv_errors = |{ cv_errors }원가요소범주는 숫자로 입력; |.
  ENDIF.
  IF is_raw-zuawa IS NOT INITIAL AND is_raw-zuawa CN '0123456789'.
    cv_errors = |{ cv_errors }정렬키는 숫자로 입력; |.
  ENDIF.
ENDFORM.

FORM plan_actions.
  LOOP AT gt_acc ASSIGNING FIELD-SYMBOL(<acc>).
    IF <acc>-exist_coa = abap_false.
      <acc>-action = '생성'.
    ELSEIF p_ccd = abap_true AND <acc>-exist_cc = abap_false.
      <acc>-action = '확장'.
    ELSEIF p_chg = abap_true.
      <acc>-action = '변경'.
    ELSE.
      <acc>-action = '스킵'.
    ENDIF.
  ENDLOOP.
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
      READ TABLE gt_log TRANSPORTING NO FIELDS WITH KEY srcrow = ls_a-srcrow.
      CHECK sy-subrc <> 0.
      CLEAR ls_log.
      ls_log-icon   = icon_led_green.
      ls_log-srcrow = ls_a-srcrow.
      ls_log-saknr  = ls_a-saknr.
      ls_log-txt20  = ls_a-txt20.
      ls_log-action = ls_a-action.
      ls_log-status = 'I'.
      IF ls_a-action = '스킵'.
        ls_log-icon = icon_led_inactive.
        ls_log-msgtxt = '기존 계정 변경 옵션 미선택: 실행 시 스킵'.
      ELSE.
        ls_log-msgtxt = |저장 안 함: { ls_a-action } 예정 / 유형={ ls_a-acctype } | &&
                       |그룹={ ls_a-ktoks } 통화={ ls_a-waers }|.
      ENDIF.
      IF ls_a-notes IS NOT INITIAL.
        ls_log-msgtxt = |{ ls_log-msgtxt } / { ls_a-notes }|.
      ENDIF.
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
            |오류 { lv_e } · 예정/스킵/등록 { lv_i }|.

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

