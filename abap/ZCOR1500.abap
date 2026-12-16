*&---------------------------------------------------------------------*
*& Report ZCOR1500
*&---------------------------------------------------------------------*
*& 전표 상세조회 리포트 (ACDOCA 기반)                          V2.0
*&
*& - 대상   : SAP S/4HANA (ACDOCA). 문법은 Classic ABAP
*&            Z 사전객체 / 화면 / GUI Status / 메시지클래스 / 텍스트요소 없음
*&            → SE38 에 소스만 붙여넣고 활성화하면 동작
*& - 원본   : ZRFI0010 (인클루드 7개, 화면 0100) 을 단일 소스로 재작성
*& - 기본   : 전표 라인 단위. ACDOCA ⟕ BKPF
*&            BKPF : 전표유형 / 헤더텍스트 / 입력자ID / 입력일 / 입력시간
*&            LEFT OUTER JOIN → BKPF 헤더가 없는 전표도 빠지지 않음(헤더 컬럼만 빈칸)
*&            전기일은 ACDOCA-BUDAT (BKPF-BUDAT 와 같은 값)
*& - 계정별 조회 체크 : BKPF 조인 없이 계정 + 코스트센터 + WBS + 오더 별 금액 합계
*&            (선택한 전기기간 전체 합계, DB 에서 SUM / GROUP BY)
*& - 조건   : 계정(41* 패턴 가능) 또는 원가요소 그룹 필수
*&            코스트센터 / 코스트센터 그룹 / 오더 / WBS 선택
*& - CO-PA  : ACDOCA-PAOBJNR 가 있으면 CO-PA 로 넘어간 라인
*& - 텍스트 : 계정명(SKAT) / 코스트센터명(CSKT) / WBS명(PRPS) / 오더명(AUFK)
*& - 핫스팟 : 전표번호→FB03, 계정→FS00, 코스트센터→KS03, 오더→KO03,
*&            WBS→CJ03, 금액→FAGLB03
*& - 레이아웃 저장 : 전표 라인 / 계정별 조회를 따로 저장
*&---------------------------------------------------------------------*
*& 변경 이력
*& v1.0  2026-11-30  최초 작성 (ZRFI0010 기반 단일 소스)
*&                   Yearly Reporting 삭제, BKPF 헤더 정보·오더명·계정별 조회 추가
*& v2.0  2026-12-16  ① 코스트센터 그룹 조건 (세트클래스 0101) + F4 표준 팝업
*&                   ② 원가요소 그룹 조건 (세트클래스 0102) + F4 표준 팝업
*&                      → 계정 또는 원가요소 그룹 중 하나는 필수
*&                   ③ 계정 패턴(41* 등) 입력 시 조회할 때 앞에 00 자동 보정
*&                   ④ CO-PA 전표 표시 (ACDOCA-PAOBJNR 있음 = CO-PA 로 넘어간 라인)
*&                      전표 라인 : CO-PA 체크 + PA 세그먼트 번호
*&                      계정별    : CO-PA 체크 + CO-PA 금액(합계 중 CO-PA 분)
*&                   ⑤ 1월 실행 시 전기기간 기본값 = 전년도 012
*&                   ⑥ 그룹 F4 : K_GROUP_SELECT (CLASS '0H', LIKE 유형 변수로 전달)
*&---------------------------------------------------------------------*
REPORT zcor1500.

TABLES: acdoca, prps.

CONSTANTS: gc_rldnr  TYPE acdoca-rldnr VALUE '0L',    "주원장
           gc_cls_cc TYPE c LENGTH 4 VALUE '0101',     "세트클래스 : 코스트센터 그룹
           gc_cls_ce TYPE c LENGTH 4 VALUE '0102'.     "세트클래스 : 원가요소 그룹

*----------------------------------------------------------------------*
* 타입
*----------------------------------------------------------------------*
TYPES: BEGIN OF ty_line,                     "전표 라인 (SELECT 필드 순서)
         rbukrs     TYPE acdoca-rbukrs,
         gjahr      TYPE acdoca-gjahr,
         belnr      TYPE acdoca-belnr,
         docln      TYPE acdoca-docln,
         poper      TYPE acdoca-poper,
         budat      TYPE acdoca-budat,
         rbusa      TYPE acdoca-rbusa,
         rfarea     TYPE acdoca-rfarea,
         prctr      TYPE acdoca-prctr,
         racct      TYPE acdoca-racct,
         rcntr      TYPE acdoca-rcntr,
         aufnr      TYPE acdoca-aufnr,
         matnr      TYPE acdoca-matnr,
         ps_psp_pnr TYPE acdoca-ps_psp_pnr,
         sgtxt      TYPE acdoca-sgtxt,
         hsl        TYPE acdoca-hsl,
         rhcur      TYPE acdoca-rhcur,
         paobjnr    TYPE acdoca-paobjnr,         "PA 세그먼트 (있으면 CO-PA)
         blart      TYPE bkpf-blart,             "전표유형
         bktxt      TYPE bkpf-bktxt,             "헤더텍스트
         usnam      TYPE bkpf-usnam,             "입력자ID
         cpudt      TYPE bkpf-cpudt,             "입력일
         cputm      TYPE bkpf-cputm,             "입력시간
       END OF ty_line.

TYPES: BEGIN OF ty_acct,                     "계정별 합계 (SELECT 필드 순서)
         rbukrs     TYPE acdoca-rbukrs,
         racct      TYPE acdoca-racct,
         rcntr      TYPE acdoca-rcntr,
         ps_psp_pnr TYPE acdoca-ps_psp_pnr,
         aufnr      TYPE acdoca-aufnr,
         rhcur      TYPE acdoca-rhcur,
         hsl        TYPE acdoca-hsl,
       END OF ty_acct.

TYPES: BEGIN OF ty_alv,                      "출력 (두 모드 공용)
         zyearmon TYPE c LENGTH 7,             "년월 YYYY/MM
         rbukrs   TYPE acdoca-rbukrs,
         belnr    TYPE acdoca-belnr,
         docln    TYPE acdoca-docln,
         budat    TYPE acdoca-budat,
         blart    TYPE bkpf-blart,
         bktxt    TYPE bkpf-bktxt,
         usnam    TYPE bkpf-usnam,
         cpudt    TYPE bkpf-cpudt,
         cputm    TYPE bkpf-cputm,
         rbusa    TYPE acdoca-rbusa,
         rfarea   TYPE acdoca-rfarea,
         prctr    TYPE acdoca-prctr,
         racct    TYPE acdoca-racct,
         txt50    TYPE skat-txt50,             "계정명
         rcntr    TYPE acdoca-rcntr,
         ktext    TYPE cskt-ktext,             "코스트센터명
         aufnr    TYPE acdoca-aufnr,
         otext    TYPE aufk-ktext,             "오더명
         matnr    TYPE acdoca-matnr,
         posid    TYPE prps-posid,             "WBS (외부번호)
         post1    TYPE prps-post1,             "WBS명
         sgtxt    TYPE acdoca-sgtxt,
         hsl      TYPE acdoca-hsl,
         rhcur    TYPE acdoca-rhcur,
         copa     TYPE c LENGTH 1,             "CO-PA 전표 여부 (X)
         paobjnr  TYPE acdoca-paobjnr,         "PA 세그먼트 번호
         hsl_copa TYPE acdoca-hsl,             "계정별 : 합계 중 CO-PA 금액
         pspnr    TYPE acdoca-ps_psp_pnr,      "WBS 내부번호 (화면 미표시)
       END OF ty_alv.

TYPES: BEGIN OF ty_key,                      "텍스트 조회 키
         racct TYPE acdoca-racct,
         rcntr TYPE acdoca-rcntr,
         pspnr TYPE acdoca-ps_psp_pnr,
         aufnr TYPE acdoca-aufnr,
       END OF ty_key.

TYPES: BEGIN OF ty_skat,
         saknr TYPE skat-saknr,
         txt50 TYPE skat-txt50,
       END OF ty_skat.

* 코스트센터 명칭은 유효기간별로 여러 행 → 종료일(DATBI)도 읽어 1행만 남김
TYPES: BEGIN OF ty_cskt,
         kostl TYPE cskt-kostl,
         datbi TYPE cskt-datbi,
         ktext TYPE cskt-ktext,
       END OF ty_cskt.

TYPES: BEGIN OF ty_prps,
         pspnr TYPE prps-pspnr,
         posid TYPE prps-posid,
         post1 TYPE prps-post1,
       END OF ty_prps.

TYPES: BEGIN OF ty_aufk,
         aufnr TYPE aufk-aufnr,
         ktext TYPE aufk-ktext,
       END OF ty_aufk.

TYPES: ty_t_set TYPE STANDARD TABLE OF rgsb4 WITH DEFAULT KEY.  "그룹 값 범위

*----------------------------------------------------------------------*
* 전역 데이터
*----------------------------------------------------------------------*
DATA: gt_line TYPE STANDARD TABLE OF ty_line,
      gs_line TYPE ty_line,
      gt_acct TYPE STANDARD TABLE OF ty_acct,
      gs_acct TYPE ty_acct,
      gt_alv  TYPE STANDARD TABLE OF ty_alv,
      gs_alv  TYPE ty_alv.

DATA: gt_skat TYPE SORTED TABLE OF ty_skat WITH UNIQUE KEY saknr,
      gt_cskt TYPE SORTED TABLE OF ty_cskt WITH UNIQUE KEY kostl,
      gt_prps TYPE SORTED TABLE OF ty_prps WITH UNIQUE KEY pspnr,
      gt_aufk TYPE SORTED TABLE OF ty_aufk WITH UNIQUE KEY aufnr.

DATA: gt_fcat TYPE lvc_t_fcat,
      gs_fcat TYPE lvc_s_fcat.

DATA: gv_kokrs  TYPE tka02-kokrs.            "회사코드의 관리회계영역

DATA: gr_pspnr TYPE RANGE OF prps-pspnr,     "WBS 내부번호 조건
      gs_pspnr LIKE LINE OF gr_pspnr.

DATA: gr_racct TYPE RANGE OF acdoca-racct,   "계정 조건 (00 보정 후)
      gr_egrp  TYPE RANGE OF acdoca-racct,   "원가요소 그룹을 푼 계정 조건
      gr_rcntr TYPE RANGE OF acdoca-rcntr.   "코스트센터 그룹을 푼 조건

DATA: gv_paobj_init TYPE acdoca-paobjnr.     "PA 세그먼트 초기값 (0000000000)

*----------------------------------------------------------------------*
* 선택화면 (문구는 INITIALIZATION 에서 세팅 → 텍스트요소 불필요)
*----------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF BLOCK b01 WITH FRAME TITLE gv_t01.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c01 FOR FIELD p_bukrs.
    SELECTION-SCREEN POSITION 33.
    PARAMETERS p_bukrs TYPE acdoca-rbukrs MEMORY ID buk MODIF ID req.
  SELECTION-SCREEN END OF LINE.

  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c02 FOR FIELD p_gjahr.
    SELECTION-SCREEN POSITION 33.
    PARAMETERS p_gjahr TYPE acdoca-gjahr DEFAULT sy-datum(4) MODIF ID req.
  SELECTION-SCREEN END OF LINE.

  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c03 FOR FIELD s_poper.
    SELECT-OPTIONS s_poper FOR acdoca-poper MODIF ID req.
  SELECTION-SCREEN END OF LINE.

  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c04 FOR FIELD s_racct.
    SELECT-OPTIONS s_racct FOR acdoca-racct.
  SELECTION-SCREEN END OF LINE.

  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c10 FOR FIELD p_egrp.
    SELECTION-SCREEN POSITION 33.
    PARAMETERS p_egrp TYPE setleaf-setname.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b01.

SELECTION-SCREEN BEGIN OF BLOCK b02 WITH FRAME TITLE gv_t02.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c05 FOR FIELD s_rcntr.
    SELECT-OPTIONS s_rcntr FOR acdoca-rcntr.
  SELECTION-SCREEN END OF LINE.

  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c09 FOR FIELD p_kgrp.
    SELECTION-SCREEN POSITION 33.
    PARAMETERS p_kgrp TYPE setleaf-setname.
  SELECTION-SCREEN END OF LINE.

  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c06 FOR FIELD s_aufnr.
    SELECT-OPTIONS s_aufnr FOR acdoca-aufnr.
  SELECTION-SCREEN END OF LINE.

  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(28) gv_c07 FOR FIELD s_posid.
    SELECT-OPTIONS s_posid FOR prps-posid.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b02.

SELECTION-SCREEN BEGIN OF LINE.
  PARAMETERS p_acct AS CHECKBOX.
  SELECTION-SCREEN COMMENT 3(60) gv_c08 FOR FIELD p_acct.
SELECTION-SCREEN END OF LINE.

*----------------------------------------------------------------------*
INITIALIZATION.
*----------------------------------------------------------------------*
  gv_t01 = '조회 조건'.
  gv_t02 = '추가 조건'.
  gv_c01 = '회사코드'.
  gv_c02 = '회계연도'.
  gv_c03 = '전기기간'.
  gv_c04 = '계정 (41* 입력 가능)'.
  gv_c05 = '코스트센터'.
  gv_c06 = '오더'.
  gv_c07 = 'WBS요소'.
  gv_c08 = '계정별 조회 (계정+코스트센터+WBS+오더별 합계)'.
  gv_c09 = '코스트센터 그룹'.
  gv_c10 = '원가요소 그룹'.

* 전기기간 기본값 : 전월 (POPER 는 NUMC(3) → '11' 이 '011' 로 들어감)
* 1월에 실행하면 전년도 012
  CLEAR s_poper.
  s_poper-sign   = 'I'.
  s_poper-option = 'BT'.
  IF sy-datum+4(2) = '01'.
    p_gjahr        = sy-datum(4) - 1.
    s_poper-low    = '012'.
    s_poper-high   = '012'.
  ELSE.
    s_poper-low    = sy-datum+4(2) - 1.
    s_poper-high   = sy-datum+4(2) - 1.
  ENDIF.
  APPEND s_poper.

*----------------------------------------------------------------------*
AT SELECTION-SCREEN OUTPUT.
*----------------------------------------------------------------------*
* 필수 항목 * 표시 (실제 점검은 실행 시에만 → 다중선택 버튼 등에서 오류 안 남)
  LOOP AT SCREEN.
    IF screen-group1 = 'REQ'.
      IF screen-name CS 'HIGH'.
        screen-required = '0'.
      ELSE.
        screen-required = '2'.
      ENDIF.
      MODIFY SCREEN.
    ENDIF.
  ENDLOOP.

*----------------------------------------------------------------------*
AT SELECTION-SCREEN.
*----------------------------------------------------------------------*
* 실행(F8) / 백그라운드 / 인쇄 / 엔터 때만 점검
  IF sy-ucomm = 'ONLI' OR sy-ucomm = 'SJOB' OR sy-ucomm = 'PRIN'
  OR sy-ucomm = space.
    PERFORM check_mandatory.
    PERFORM check_bukrs.
    PERFORM check_period.
  ENDIF.

*----------------------------------------------------------------------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_kgrp.
*----------------------------------------------------------------------*
* 코스트센터 그룹 F4 (표준 그룹 선택 팝업)
  PERFORM f4_group USING 'KOSTL' CHANGING p_kgrp.

*----------------------------------------------------------------------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_egrp.
*----------------------------------------------------------------------*
* 원가요소 그룹 F4 (표준 그룹 선택 팝업)
  PERFORM f4_group USING 'KSTAR' CHANGING p_egrp.

*----------------------------------------------------------------------*
START-OF-SELECTION.
*----------------------------------------------------------------------*
  PERFORM convert_wbs.
  PERFORM prepare_ranges.
  IF p_acct = 'X'.
    PERFORM select_acct.
  ELSE.
    PERFORM select_line.
  ENDIF.
  PERFORM select_text.
  PERFORM fill_text.
  PERFORM build_fcat.
  PERFORM display_alv.

*&---------------------------------------------------------------------*
*& 필수 입력 (계정 또는 원가요소 그룹 중 하나는 필수)
*&---------------------------------------------------------------------*
FORM check_mandatory.
  IF p_bukrs IS INITIAL.
    MESSAGE '회사코드를 입력하십시오.' TYPE 'E'.
  ENDIF.
  IF p_gjahr IS INITIAL.
    MESSAGE '회계연도를 입력하십시오.' TYPE 'E'.
  ENDIF.
  IF s_poper[] IS INITIAL.
    MESSAGE '전기기간을 입력하십시오.' TYPE 'E'.
  ENDIF.
  IF s_racct[] IS INITIAL AND p_egrp IS INITIAL.
    MESSAGE '계정 또는 원가요소 그룹을 입력하십시오.' TYPE 'E'.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 회사코드 존재 + 조회 권한(F_BKPF_BUK, 03)
*&---------------------------------------------------------------------*
FORM check_bukrs.
  DATA: lv_bukrs TYPE t001-bukrs,
        lv_msg   TYPE string.

  CHECK p_bukrs IS NOT INITIAL.

  SELECT SINGLE bukrs FROM t001 INTO lv_bukrs WHERE bukrs = p_bukrs.
  IF sy-subrc <> 0.
    CONCATENATE '회사코드' p_bukrs '이(가) 존재하지 않습니다.'
           INTO lv_msg SEPARATED BY space.
    MESSAGE lv_msg TYPE 'E'.
  ENDIF.

  AUTHORITY-CHECK OBJECT 'F_BKPF_BUK'
           ID 'BUKRS' FIELD p_bukrs
           ID 'ACTVT' FIELD '03'.
  IF sy-subrc <> 0.
    CONCATENATE '회사코드' p_bukrs '에 대한 조회 권한이 없습니다.'
           INTO lv_msg SEPARATED BY space.
    MESSAGE lv_msg TYPE 'E'.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 전기기간 001 ~ 016 (000 = 잔액이월 기간은 대상 아님)
*&---------------------------------------------------------------------*
FORM check_period.
  LOOP AT s_poper.
    IF s_poper-low = '000' OR s_poper-low > '016' OR s_poper-high > '016'.
      MESSAGE '전기기간은 001 ~ 016 사이로 입력하십시오.' TYPE 'E'.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& WBS 외부번호(POSID) → 내부번호(PSPNR) 조건
*&---------------------------------------------------------------------*
FORM convert_wbs.
  DATA: lt_prps TYPE STANDARD TABLE OF ty_prps,
        ls_prps TYPE ty_prps.

  CLEAR gr_pspnr.
  CHECK s_posid[] IS NOT INITIAL.

  SELECT pspnr posid post1 FROM prps INTO TABLE lt_prps
   WHERE posid IN s_posid.
  IF lt_prps IS INITIAL.
    MESSAGE '입력한 WBS 요소가 존재하지 않습니다.' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  LOOP AT lt_prps INTO ls_prps.
    CLEAR gs_pspnr.
    gs_pspnr-sign   = 'I'.
    gs_pspnr-option = 'EQ'.
    gs_pspnr-low    = ls_prps-pspnr.
    APPEND gs_pspnr TO gr_pspnr.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& 조회 조건 준비
*&  ① 계정 : 패턴(41* 등)이면 앞에 00 을 붙임 (예 : 41* → 0041*)
*&     EQ / BT 는 선택화면이 이미 00 을 붙여 줌 (변환루틴 ALPHA)
*&  ② 원가요소 그룹 (0102) → 계정 범위
*&  ③ 코스트센터 그룹 (0101) → 코스트센터 범위
*&---------------------------------------------------------------------*
FORM prepare_ranges.
  DATA: ls_racct LIKE LINE OF gr_racct,
        ls_egrp  LIKE LINE OF gr_egrp,
        ls_rcntr LIKE LINE OF gr_rcntr,
        lt_set   TYPE ty_t_set,
        ls_set   TYPE rgsb4,
        lv_msg   TYPE string.

  CLEAR: gr_racct, gr_egrp, gr_rcntr, gv_kokrs.

  SELECT SINGLE kokrs FROM tka02 INTO gv_kokrs WHERE bukrs = p_bukrs.

* ① 계정 패턴 보정
  LOOP AT s_racct.
    CLEAR ls_racct.
    MOVE-CORRESPONDING s_racct TO ls_racct.
    IF ls_racct-option = 'CP' OR ls_racct-option = 'NP'
    OR ls_racct-low CA '*+'.
      IF ls_racct-low(1) CA '0123456789' AND ls_racct-low(2) <> '00'.
        CONCATENATE '00' ls_racct-low INTO ls_racct-low.
      ENDIF.
    ENDIF.
    APPEND ls_racct TO gr_racct.
  ENDLOOP.

* ②③ 그룹은 관리회계영역이 있어야 풀 수 있음
  IF ( p_egrp IS NOT INITIAL OR p_kgrp IS NOT INITIAL )
     AND gv_kokrs IS INITIAL.
    MESSAGE '회사코드에 연결된 관리회계영역이 없습니다.'
            TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

* ② 원가요소 그룹
  IF p_egrp IS NOT INITIAL.
    PERFORM expand_set USING gc_cls_ce p_egrp CHANGING lt_set.
    IF lt_set IS INITIAL.
      CONCATENATE '원가요소 그룹' p_egrp '이(가) 없거나 값이 없습니다.'
             INTO lv_msg SEPARATED BY space.
      MESSAGE lv_msg TYPE 'S' DISPLAY LIKE 'E'.
      LEAVE LIST-PROCESSING.
    ENDIF.
    LOOP AT lt_set INTO ls_set.
      CLEAR ls_egrp.
      ls_egrp-sign = 'I'.
      ls_egrp-low  = ls_set-from.
      IF ls_set-to IS INITIAL OR ls_set-to = ls_set-from.
        ls_egrp-option = 'EQ'.
      ELSE.
        ls_egrp-option = 'BT'.
        ls_egrp-high   = ls_set-to.
      ENDIF.
      APPEND ls_egrp TO gr_egrp.
    ENDLOOP.
  ENDIF.

* ③ 코스트센터 그룹
  IF p_kgrp IS NOT INITIAL.
    CLEAR lt_set.
    PERFORM expand_set USING gc_cls_cc p_kgrp CHANGING lt_set.
    IF lt_set IS INITIAL.
      CONCATENATE '코스트센터 그룹' p_kgrp '이(가) 없거나 값이 없습니다.'
             INTO lv_msg SEPARATED BY space.
      MESSAGE lv_msg TYPE 'S' DISPLAY LIKE 'E'.
      LEAVE LIST-PROCESSING.
    ENDIF.
    LOOP AT lt_set INTO ls_set.
      CLEAR ls_rcntr.
      ls_rcntr-sign = 'I'.
      ls_rcntr-low  = ls_set-from.
      IF ls_set-to IS INITIAL OR ls_set-to = ls_set-from.
        ls_rcntr-option = 'EQ'.
      ELSE.
        ls_rcntr-option = 'BT'.
        ls_rcntr-high   = ls_set-to.
      ENDIF.
      APPEND ls_rcntr TO gr_rcntr.
    ENDLOOP.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 그룹(세트) 풀기 : 하위 그룹까지 모든 값 범위를 읽음
*&  세트 ID = 세트클래스(4) + 관리회계영역(4) + 그룹 이름
*&---------------------------------------------------------------------*
FORM expand_set USING    pv_class TYPE c
                         pv_group TYPE c
                CHANGING ct_set   TYPE ty_t_set.
  DATA: lv_setid TYPE sethier-setid.

  CLEAR ct_set.
  CONCATENATE pv_class gv_kokrs pv_group INTO lv_setid.

  CALL FUNCTION 'G_SET_GET_ALL_VALUES'
    EXPORTING
      setnr         = lv_setid
    TABLES
      set_values    = ct_set
    EXCEPTIONS
      set_not_found = 1
      OTHERS        = 2.
  IF sy-subrc <> 0.
    CLEAR ct_set.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 전표 라인 조회 : ACDOCA ⟕ BKPF
*&---------------------------------------------------------------------*
FORM select_line.
  DATA: lv_mm TYPE c LENGTH 2.

  CLEAR: gt_line, gt_alv.

  SELECT a~rbukrs a~gjahr a~belnr a~docln a~poper a~budat a~rbusa a~rfarea
         a~prctr a~racct a~rcntr a~aufnr a~matnr a~ps_psp_pnr a~sgtxt
         a~hsl a~rhcur a~paobjnr
         b~blart b~bktxt b~usnam b~cpudt b~cputm
    FROM acdoca AS a
    LEFT OUTER JOIN bkpf AS b
      ON  b~bukrs = a~rbukrs
      AND b~belnr = a~belnr
      AND b~gjahr = a~gjahr
    INTO TABLE gt_line
   WHERE a~rldnr      = gc_rldnr
     AND a~rbukrs     = p_bukrs
     AND a~gjahr      = p_gjahr
     AND a~poper      IN s_poper
     AND a~racct      IN gr_racct
     AND a~racct      IN gr_egrp
     AND a~rcntr      IN s_rcntr
     AND a~rcntr      IN gr_rcntr
     AND a~aufnr      IN s_aufnr
     AND a~ps_psp_pnr IN gr_pspnr.

  IF gt_line IS INITIAL.
    MESSAGE '조회 조건에 해당하는 데이터가 없습니다.' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  SORT gt_line BY poper belnr docln.

  LOOP AT gt_line INTO gs_line.
    CLEAR gs_alv.
    MOVE-CORRESPONDING gs_line TO gs_alv.
    gs_alv-pspnr = gs_line-ps_psp_pnr.
    lv_mm = gs_line-poper+1(2).
    CONCATENATE gs_line-gjahr '/' lv_mm INTO gs_alv-zyearmon.
*   PA 세그먼트가 있으면 CO-PA 로 넘어간 라인
    IF gs_line-paobjnr IS NOT INITIAL.
      gs_alv-copa = 'X'.
    ENDIF.
    APPEND gs_alv TO gt_alv.
  ENDLOOP.
  FREE gt_line.
ENDFORM.

*&---------------------------------------------------------------------*
*& 계정별 조회 : 계정 + 코스트센터 + WBS + 오더 별 합계 (BKPF 조인 없음)
*&  CO-PA 금액 = 같은 조건에서 PA 세그먼트가 있는 라인만 합계
*&---------------------------------------------------------------------*
FORM select_acct.
  DATA: lt_copa TYPE SORTED TABLE OF ty_acct
                WITH NON-UNIQUE KEY rbukrs racct rcntr ps_psp_pnr aufnr rhcur,
        ls_copa TYPE ty_acct.

  CLEAR: gt_acct, gt_alv.

  SELECT rbukrs racct rcntr ps_psp_pnr aufnr rhcur SUM( hsl )
    FROM acdoca
    INTO TABLE gt_acct
   WHERE rldnr      = gc_rldnr
     AND rbukrs     = p_bukrs
     AND gjahr      = p_gjahr
     AND poper      IN s_poper
     AND racct      IN gr_racct
     AND racct      IN gr_egrp
     AND rcntr      IN s_rcntr
     AND rcntr      IN gr_rcntr
     AND aufnr      IN s_aufnr
     AND ps_psp_pnr IN gr_pspnr
   GROUP BY rbukrs racct rcntr ps_psp_pnr aufnr rhcur.

  IF gt_acct IS INITIAL.
    MESSAGE '조회 조건에 해당하는 데이터가 없습니다.' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

* CO-PA 로 넘어간 금액 (PA 세그먼트 있는 라인)
  SELECT rbukrs racct rcntr ps_psp_pnr aufnr rhcur SUM( hsl )
    FROM acdoca
    INTO TABLE lt_copa
   WHERE rldnr      = gc_rldnr
     AND rbukrs     = p_bukrs
     AND gjahr      = p_gjahr
     AND poper      IN s_poper
     AND racct      IN gr_racct
     AND racct      IN gr_egrp
     AND rcntr      IN s_rcntr
     AND rcntr      IN gr_rcntr
     AND aufnr      IN s_aufnr
     AND ps_psp_pnr IN gr_pspnr
     AND paobjnr    <> gv_paobj_init
   GROUP BY rbukrs racct rcntr ps_psp_pnr aufnr rhcur.

  LOOP AT gt_acct INTO gs_acct.
    CLEAR gs_alv.
    MOVE-CORRESPONDING gs_acct TO gs_alv.
    gs_alv-pspnr = gs_acct-ps_psp_pnr.

    READ TABLE lt_copa INTO ls_copa
         WITH TABLE KEY rbukrs     = gs_acct-rbukrs
                        racct      = gs_acct-racct
                        rcntr      = gs_acct-rcntr
                        ps_psp_pnr = gs_acct-ps_psp_pnr
                        aufnr      = gs_acct-aufnr
                        rhcur      = gs_acct-rhcur.
    IF sy-subrc = 0.
      gs_alv-copa     = 'X'.
      gs_alv-hsl_copa = ls_copa-hsl.
    ENDIF.

    APPEND gs_alv TO gt_alv.
  ENDLOOP.
  FREE gt_acct.
ENDFORM.

*&---------------------------------------------------------------------*
*& 텍스트 조회 : 계정명 / 코스트센터명 / WBS / 오더명 (중복 제거 후 FAE)
*&---------------------------------------------------------------------*
FORM select_text.
  DATA: lt_key     TYPE STANDARD TABLE OF ty_key,
        lt_k       TYPE STANDARD TABLE OF ty_key,
        ls_key     TYPE ty_key,
        lt_cskt    TYPE STANDARD TABLE OF ty_cskt,
        ls_cskt    TYPE ty_cskt,
        lv_ktopl   TYPE t001-ktopl,
        lv_keydate TYPE sy-datum.

  CLEAR: gt_skat, gt_cskt, gt_prps, gt_aufk, gv_kokrs.

  SELECT SINGLE ktopl FROM t001  INTO lv_ktopl WHERE bukrs = p_bukrs.
  SELECT SINGLE kokrs FROM tka02 INTO gv_kokrs WHERE bukrs = p_bukrs.

  LOOP AT gt_alv INTO gs_alv.
    ls_key-racct = gs_alv-racct.
    ls_key-rcntr = gs_alv-rcntr.
    ls_key-pspnr = gs_alv-pspnr.
    ls_key-aufnr = gs_alv-aufnr.
    APPEND ls_key TO lt_key.
*   코스트센터명 기준일 = 조회 결과의 가장 늦은 전기일 (전표 라인 모드)
    IF gs_alv-budat > lv_keydate.
      lv_keydate = gs_alv-budat.
    ENDIF.
  ENDLOOP.

* 계정별 조회는 전기일이 없으므로 회계연도 말일(당해연도면 오늘)
  IF lv_keydate IS INITIAL.
    IF p_gjahr = sy-datum(4).
      lv_keydate = sy-datum.
    ELSE.
      CONCATENATE p_gjahr '1231' INTO lv_keydate.
    ENDIF.
  ENDIF.

* 계정명
  lt_k = lt_key.
  SORT lt_k BY racct.
  DELETE ADJACENT DUPLICATES FROM lt_k COMPARING racct.
  DELETE lt_k WHERE racct IS INITIAL.
  IF lt_k IS NOT INITIAL AND lv_ktopl IS NOT INITIAL.
    SELECT saknr txt50 FROM skat INTO TABLE gt_skat
       FOR ALL ENTRIES IN lt_k
     WHERE spras = sy-langu
       AND ktopl = lv_ktopl
       AND saknr = lt_k-racct.
  ENDIF.

* 코스트센터명 (시간종속)
*   기준일에 유효한 명칭을 먼저 쓰고, 기준일 전에 닫힌 코스트센터는 가장 최근 명칭
  lt_k = lt_key.
  SORT lt_k BY rcntr.
  DELETE ADJACENT DUPLICATES FROM lt_k COMPARING rcntr.
  DELETE lt_k WHERE rcntr IS INITIAL.
  IF lt_k IS NOT INITIAL AND gv_kokrs IS NOT INITIAL.
    SELECT kostl datbi ktext FROM cskt INTO TABLE lt_cskt
       FOR ALL ENTRIES IN lt_k
     WHERE spras = sy-langu
       AND kokrs = gv_kokrs
       AND kostl = lt_k-rcntr.

    SORT lt_cskt BY kostl ASCENDING datbi ASCENDING.
    LOOP AT lt_cskt INTO ls_cskt WHERE datbi >= lv_keydate.
      INSERT ls_cskt INTO TABLE gt_cskt.     "코스트센터별 첫 행만 들어감
    ENDLOOP.
    SORT lt_cskt BY kostl ASCENDING datbi DESCENDING.
    LOOP AT lt_cskt INTO ls_cskt.
      INSERT ls_cskt INTO TABLE gt_cskt.     "이미 있으면 무시(sy-subrc 4)
    ENDLOOP.
  ENDIF.

* WBS
  lt_k = lt_key.
  SORT lt_k BY pspnr.
  DELETE ADJACENT DUPLICATES FROM lt_k COMPARING pspnr.
  DELETE lt_k WHERE pspnr IS INITIAL.
  IF lt_k IS NOT INITIAL.
    SELECT pspnr posid post1 FROM prps INTO TABLE gt_prps
       FOR ALL ENTRIES IN lt_k
     WHERE pspnr = lt_k-pspnr.
  ENDIF.

* 오더명
  lt_k = lt_key.
  SORT lt_k BY aufnr.
  DELETE ADJACENT DUPLICATES FROM lt_k COMPARING aufnr.
  DELETE lt_k WHERE aufnr IS INITIAL.
  IF lt_k IS NOT INITIAL.
    SELECT aufnr ktext FROM aufk INTO TABLE gt_aufk
       FOR ALL ENTRIES IN lt_k
     WHERE aufnr = lt_k-aufnr.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 텍스트 매핑
*&---------------------------------------------------------------------*
FORM fill_text.
  DATA: ls_skat TYPE ty_skat,
        ls_cskt TYPE ty_cskt,
        ls_prps TYPE ty_prps,
        ls_aufk TYPE ty_aufk.
  FIELD-SYMBOLS <ls_alv> TYPE ty_alv.

  LOOP AT gt_alv ASSIGNING <ls_alv>.
    READ TABLE gt_skat INTO ls_skat WITH TABLE KEY saknr = <ls_alv>-racct.
    IF sy-subrc = 0.
      <ls_alv>-txt50 = ls_skat-txt50.
    ENDIF.

    IF <ls_alv>-rcntr IS NOT INITIAL.
      READ TABLE gt_cskt INTO ls_cskt WITH TABLE KEY kostl = <ls_alv>-rcntr.
      IF sy-subrc = 0.
        <ls_alv>-ktext = ls_cskt-ktext.
      ENDIF.
    ENDIF.

    IF <ls_alv>-pspnr IS NOT INITIAL.
      READ TABLE gt_prps INTO ls_prps WITH TABLE KEY pspnr = <ls_alv>-pspnr.
      IF sy-subrc = 0.
        <ls_alv>-posid = ls_prps-posid.
        <ls_alv>-post1 = ls_prps-post1.
      ENDIF.
    ENDIF.

    IF <ls_alv>-aufnr IS NOT INITIAL.
      READ TABLE gt_aufk INTO ls_aufk WITH TABLE KEY aufnr = <ls_alv>-aufnr.
      IF sy-subrc = 0.
        <ls_alv>-otext = ls_aufk-ktext.
      ENDIF.
    ENDIF.
  ENDLOOP.

  IF p_acct = 'X'.
    SORT gt_alv BY racct rcntr posid aufnr.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 필드카탈로그 (REF_TABLE/REF_FIELD → ALV 가 변환루틴·편집형식 적용)
*&---------------------------------------------------------------------*
FORM build_fcat.
  CLEAR gt_fcat.

  IF p_acct = 'X'.
*   계정별 조회 : 계정 + 코스트센터 + WBS + 오더
    PERFORM add_fcat USING 'RBUKRS'   'ACDOCA' 'RBUKRS' '회사코드'     ' '.
    PERFORM add_fcat USING 'RACCT'    'ACDOCA' 'RACCT'  '계정'         'X'.
    PERFORM add_fcat USING 'TXT50'    'SKAT'   'TXT50'  '계정명'       ' '.
    PERFORM add_fcat USING 'RCNTR'    'ACDOCA' 'RCNTR'  '코스트센터'   'X'.
    PERFORM add_fcat USING 'KTEXT'    'CSKT'   'KTEXT'  '코스트센터명' ' '.
    PERFORM add_fcat USING 'POSID'    'PRPS'   'POSID'  'WBS'          'X'.
    PERFORM add_fcat USING 'POST1'    'PRPS'   'POST1'  'WBS명'        ' '.
    PERFORM add_fcat USING 'AUFNR'    'ACDOCA' 'AUFNR'  '오더'         'X'.
    PERFORM add_fcat USING 'OTEXT'    'AUFK'   'KTEXT'  '오더명'       ' '.
    PERFORM add_fcat USING 'HSL'      'ACDOCA' 'HSL'    '금액'         'X'.
    PERFORM add_fcat USING 'COPA'     ''       ''       'CO-PA'        ' '.
    PERFORM add_fcat USING 'HSL_COPA' 'ACDOCA' 'HSL'    'CO-PA 금액'   ' '.
    PERFORM add_fcat USING 'RHCUR'    'ACDOCA' 'RHCUR'  '통화'         ' '.
  ELSE.
*   전표 라인 단위
    PERFORM add_fcat USING 'ZYEARMON' ''       ''        '년월'         ' '.
    PERFORM add_fcat USING 'RBUKRS'   'ACDOCA' 'RBUKRS'  '회사코드'     ' '.
    PERFORM add_fcat USING 'BELNR'    'ACDOCA' 'BELNR'   '전표번호'     'X'.
    PERFORM add_fcat USING 'DOCLN'    'ACDOCA' 'DOCLN'   '항목'         ' '.
    PERFORM add_fcat USING 'BUDAT'    'ACDOCA' 'BUDAT'   '전기일'       ' '.
    PERFORM add_fcat USING 'BLART'    'BKPF'   'BLART'   '전표유형'     ' '.
    PERFORM add_fcat USING 'BKTXT'    'BKPF'   'BKTXT'   '헤더텍스트'   ' '.
    PERFORM add_fcat USING 'USNAM'    'BKPF'   'USNAM'   '입력자ID'     ' '.
    PERFORM add_fcat USING 'CPUDT'    'BKPF'   'CPUDT'   '입력일'       ' '.
    PERFORM add_fcat USING 'CPUTM'    'BKPF'   'CPUTM'   '입력시간'     ' '.
    PERFORM add_fcat USING 'RBUSA'    'ACDOCA' 'RBUSA'   '사업영역'     ' '.
    PERFORM add_fcat USING 'RFAREA'   'ACDOCA' 'RFAREA'  '기능영역'     ' '.
    PERFORM add_fcat USING 'PRCTR'    'ACDOCA' 'PRCTR'   '손익센터'     ' '.
    PERFORM add_fcat USING 'RACCT'    'ACDOCA' 'RACCT'   '계정'         'X'.
    PERFORM add_fcat USING 'TXT50'    'SKAT'   'TXT50'   '계정명'       ' '.
    PERFORM add_fcat USING 'RCNTR'    'ACDOCA' 'RCNTR'   '코스트센터'   'X'.
    PERFORM add_fcat USING 'KTEXT'    'CSKT'   'KTEXT'   '코스트센터명' ' '.
    PERFORM add_fcat USING 'AUFNR'    'ACDOCA' 'AUFNR'   '오더'         'X'.
    PERFORM add_fcat USING 'OTEXT'    'AUFK'   'KTEXT'   '오더명'       ' '.
    PERFORM add_fcat USING 'MATNR'    'ACDOCA' 'MATNR'   '자재'         ' '.
    PERFORM add_fcat USING 'POSID'    'PRPS'   'POSID'   'WBS'          'X'.
    PERFORM add_fcat USING 'POST1'    'PRPS'   'POST1'   'WBS명'        ' '.
    PERFORM add_fcat USING 'SGTXT'    'ACDOCA' 'SGTXT'   '적요'         ' '.
    PERFORM add_fcat USING 'HSL'      'ACDOCA' 'HSL'     '금액'         'X'.
    PERFORM add_fcat USING 'RHCUR'    'ACDOCA' 'RHCUR'   '통화'         ' '.
    PERFORM add_fcat USING 'COPA'     ''       ''        'CO-PA'        ' '.
    PERFORM add_fcat USING 'PAOBJNR'  'ACDOCA' 'PAOBJNR' 'PA세그먼트'   ' '.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 필드카탈로그 1줄 (금액은 통화키 참조 + 합계, CO-PA 는 체크박스)
*&---------------------------------------------------------------------*
FORM add_fcat USING pv_field   TYPE c
                    pv_reftab  TYPE c
                    pv_reffld  TYPE c
                    pv_text    TYPE c
                    pv_hotspot TYPE c.
  CLEAR gs_fcat.
  gs_fcat-fieldname = pv_field.
  gs_fcat-ref_table = pv_reftab.
  gs_fcat-ref_field = pv_reffld.
  gs_fcat-coltext   = pv_text.
  gs_fcat-scrtext_s = pv_text.
  gs_fcat-scrtext_m = pv_text.
  gs_fcat-scrtext_l = pv_text.
  gs_fcat-hotspot   = pv_hotspot.
  IF pv_field = 'HSL' OR pv_field = 'HSL_COPA'.
    gs_fcat-cfieldname = 'RHCUR'.
    gs_fcat-do_sum     = 'X'.
  ENDIF.
  IF pv_field = 'COPA'.
    gs_fcat-checkbox  = 'X'.
    gs_fcat-just      = 'C'.
    gs_fcat-outputlen = 6.
  ENDIF.
  APPEND gs_fcat TO gt_fcat.
ENDFORM.

*&---------------------------------------------------------------------*
*& ALV 표시 (표준 툴바 → GUI Status 불필요, 백그라운드는 리스트 출력)
*&---------------------------------------------------------------------*
FORM display_alv.
  DATA: ls_layout  TYPE lvc_s_layo,
        ls_variant TYPE disvariant,
        lv_repid   TYPE sy-repid,
        lv_title   TYPE lvc_title,
        lv_cnt     TYPE i,
        lv_cnt_c   TYPE c LENGTH 12.

  lv_repid = sy-repid.

  ls_layout-zebra      = 'X'.
  ls_layout-cwidth_opt = 'X'.
  ls_layout-sel_mode   = 'A'.

* 레이아웃 저장 : 두 모드의 컬럼이 달라 따로 저장
  ls_variant-report = lv_repid.
  IF p_acct = 'X'.
    ls_variant-handle = 'ACCT'.
  ELSE.
    ls_variant-handle = 'LINE'.
  ENDIF.

  DESCRIBE TABLE gt_alv LINES lv_cnt.
  WRITE lv_cnt TO lv_cnt_c LEFT-JUSTIFIED.
  IF p_acct = 'X'.
    CONCATENATE '계정별 조회 (계정+코스트센터+WBS+오더) :' lv_cnt_c '건'
           INTO lv_title SEPARATED BY space.
  ELSE.
    CONCATENATE '전표 라인 단위 조회 :' lv_cnt_c '건'
           INTO lv_title SEPARATED BY space.
  ENDIF.

  CALL FUNCTION 'REUSE_ALV_GRID_DISPLAY_LVC'
    EXPORTING
      i_callback_program      = lv_repid
      i_callback_user_command = 'USER_COMMAND'
      i_grid_title            = lv_title
      is_layout_lvc           = ls_layout
      it_fieldcat_lvc         = gt_fcat
      i_save                  = 'A'
      is_variant              = ls_variant
    TABLES
      t_outtab                = gt_alv
    EXCEPTIONS
      program_error           = 1
      OTHERS                  = 2.
  IF sy-subrc <> 0.
    MESSAGE 'ALV 표시 중 오류가 발생했습니다.' TYPE 'S' DISPLAY LIKE 'E'.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 핫스팟 (값은 내부형식 그대로 넘김)
*&---------------------------------------------------------------------*
FORM user_command USING r_ucomm     LIKE sy-ucomm
                        rs_selfield TYPE slis_selfield.
  DATA: ls_alv   TYPE ty_alv,
        lv_belnr TYPE bkpf-belnr.

  CHECK r_ucomm = '&IC1'.
  READ TABLE gt_alv INTO ls_alv INDEX rs_selfield-tabindex.
  CHECK sy-subrc = 0.

  CASE rs_selfield-fieldname.
    WHEN 'BELNR'.                                  "전표 → FB03
      CHECK ls_alv-belnr IS NOT INITIAL.
*     FI 전표 헤더(BKPF)가 없는 전표는 FB03 으로 열 수 없음
      SELECT SINGLE belnr FROM bkpf INTO lv_belnr
       WHERE bukrs = ls_alv-rbukrs
         AND belnr = ls_alv-belnr
         AND gjahr = p_gjahr.
      IF sy-subrc <> 0.
        MESSAGE '전표 헤더(BKPF)가 없는 전표라 FB03 으로 열 수 없습니다.'
                TYPE 'S' DISPLAY LIKE 'W'.
        RETURN.
      ENDIF.
      SET PARAMETER ID 'BUK' FIELD ls_alv-rbukrs.
      SET PARAMETER ID 'BLN' FIELD ls_alv-belnr.
      SET PARAMETER ID 'GJR' FIELD p_gjahr.
      PERFORM call_tcode USING 'FB03'.

    WHEN 'RACCT'.                                  "계정 → FS00
      CHECK ls_alv-racct IS NOT INITIAL.
      SET PARAMETER ID 'SAK' FIELD ls_alv-racct.
      SET PARAMETER ID 'BUK' FIELD ls_alv-rbukrs.
      PERFORM call_tcode USING 'FS00'.

    WHEN 'RCNTR'.                                  "코스트센터 → KS03
      CHECK ls_alv-rcntr IS NOT INITIAL.
      SET PARAMETER ID 'CAC' FIELD gv_kokrs.
      SET PARAMETER ID 'KOS' FIELD ls_alv-rcntr.
      PERFORM call_tcode USING 'KS03'.

    WHEN 'AUFNR'.                                  "오더 → KO03
      CHECK ls_alv-aufnr IS NOT INITIAL.
      SET PARAMETER ID 'ANR' FIELD ls_alv-aufnr.
      PERFORM call_tcode USING 'KO03'.

    WHEN 'POSID'.                                  "WBS → CJ03
      CHECK ls_alv-posid IS NOT INITIAL.
      SET PARAMETER ID 'PRO' FIELD ls_alv-posid.
      PERFORM call_tcode USING 'CJ03'.

    WHEN 'HSL'.                                    "금액 → 계정 잔액 FAGLB03
      CHECK ls_alv-racct IS NOT INITIAL.
      SET PARAMETER ID 'ACC' FIELD ls_alv-racct.
      SET PARAMETER ID 'BUK' FIELD ls_alv-rbukrs.
      SET PARAMETER ID 'GJR' FIELD p_gjahr.
      PERFORM call_tcode USING 'FAGLB03'.
  ENDCASE.
ENDFORM.

*&---------------------------------------------------------------------*
*& 트랜잭션 호출 (호출 대상 T-Code 권한 체크)
*&---------------------------------------------------------------------*
FORM call_tcode USING pv_tcode TYPE c.
  DATA: lv_tcode TYPE sy-tcode,
        lv_msg   TYPE string.

  lv_tcode = pv_tcode.
  TRY.
      CALL TRANSACTION lv_tcode WITH AUTHORITY-CHECK AND SKIP FIRST SCREEN.
    CATCH cx_sy_authorization_error.
      CONCATENATE '트랜잭션' lv_tcode '실행 권한이 없습니다.'
             INTO lv_msg SEPARATED BY space.
      MESSAGE lv_msg TYPE 'S' DISPLAY LIKE 'E'.
  ENDTRY.
ENDFORM.

*&---------------------------------------------------------------------*
*& 그룹 F4 : 표준 그룹 선택 팝업 (KSH3 / KAH3 와 같은 화면)
*&  - K_GROUP_SELECT 파라미터가 LIKE 로 고정 → 같은 유형 변수로 넘김
*&  - CLASS = '0H' (CO 그룹 공통), FIELD_NAME 으로 구분
*&      KOSTL : 코스트센터 그룹 (검색필드 = 관리회계영역)
*&      KSTAR : 원가요소 그룹   (검색필드 = 계정과목표)
*&---------------------------------------------------------------------*
FORM f4_group USING    pv_field TYPE c
              CHANGING cv_group TYPE c.
  DATA: lt_dyn     TYPE STANDARD TABLE OF dynpread,
        ls_dyn     TYPE dynpread,
        lv_bukrs   TYPE t001-bukrs,
        lv_class   TYPE rgsbs-class,
        lv_field   TYPE rgsbs-field,
        lv_search  TYPE rgsbs-searchfld,
        lv_table   TYPE rgsbs-table,
        lv_kokrs   TYPE tka01-kokrs,
        lv_ktopl   TYPE tka01-ktopl,
        lv_set     TYPE c LENGTH 24,
        lv_setname TYPE rgsbs-setnr.

* 1) 아직 PAI 전이라 화면의 회사코드를 직접 읽음
  ls_dyn-fieldname = 'P_BUKRS'.
  APPEND ls_dyn TO lt_dyn.
  CALL FUNCTION 'DYNP_VALUES_READ'
    EXPORTING
      dyname     = sy-repid
      dynumb     = sy-dynnr
    TABLES
      dynpfields = lt_dyn
    EXCEPTIONS
      OTHERS     = 1.
  READ TABLE lt_dyn INTO ls_dyn INDEX 1.
  lv_bukrs = ls_dyn-fieldvalue.
  IF lv_bukrs IS INITIAL.
    lv_bukrs = p_bukrs.
  ENDIF.
  IF lv_bukrs IS INITIAL.
    MESSAGE '회사코드를 먼저 입력하십시오.' TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

* 2) 관리회계영역 / 계정과목표
  SELECT SINGLE kokrs FROM tka02 INTO lv_kokrs WHERE bukrs = lv_bukrs.
  SELECT SINGLE ktopl FROM t001  INTO lv_ktopl WHERE bukrs = lv_bukrs.

* 3) 팝업 파라미터 (모두 함수의 LIKE 유형과 같은 변수)
  lv_class = '0H'.
  lv_field = pv_field.
  lv_table = 'CCSS'.
  lv_set   = '*'.
  IF pv_field = 'KSTAR'.
    lv_search = lv_ktopl.            "원가요소 그룹 : 계정과목표
  ELSE.
    lv_search = lv_kokrs.            "코스트센터 그룹 : 관리회계영역
  ENDIF.

  CALL FUNCTION 'K_GROUP_SELECT'
    EXPORTING
      class              = lv_class
      field_name         = lv_field
      searchfld          = lv_search
      searchfld_input    = 'X'
      searchfld_required = 'X'
      set                = lv_set
      table              = lv_table
      kokrs              = lv_kokrs
      ktopl              = lv_ktopl
    IMPORTING
      set_name           = lv_setname
    EXCEPTIONS
      no_set_picked      = 1
      OTHERS             = 2.
  IF sy-subrc = 0 AND lv_setname IS NOT INITIAL.
    cv_group = lv_setname.
  ENDIF.
ENDFORM.
