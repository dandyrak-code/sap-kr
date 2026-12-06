*&---------------------------------------------------------------------*
*& Report ZCOR0680
*&---------------------------------------------------------------------*
*& 전표 상세조회 리포트 - ECC New GL 버전 (FAGLFLEXA / FAGLFLEXT 기반)
*&
*& - 대상   : SAP ECC 6.0 + New GL (Classic ABAP 문법)
*&            Z 사전객체 / 화면 / GUI Status / 메시지클래스 / 텍스트요소 없음
*&            → SE38 에 소스만 붙여넣고 활성화하면 동작
*& - 배경   : ZCOR0690(BSIS ⋈ BKPF)은 BSIS 키에서 회계연도가 6번째라
*&            계정 범위가 넓으면 여러 해 라인을 모두 읽어 시간 초과 발생
*&            → New GL 라인 테이블 FAGLFLEXA 로 재개발 (키 앞쪽에 연도)
*& - 전표 라인 조회 : FAGLFLEXA 단독 (BKPF·BSEG 조인 없음 → 속도 우선)
*&            원장(기본 0L) + 회사코드 + 연도 + 기간 + 계정 필수
*&            실적(RRCTY = 0) / 버전 001 고정
*&            금액 = HSL(현지통화, 이미 부호 반영됨 : 대변 마이너스)
*& - 계정별 조회 체크 : FAGLFLEXT(합계 테이블)의 기간별 금액 HSL01~HSL16 을
*&            선택 기간만 더함. 계정+코스트센터+기능영역+손익센터+세그먼트+사업영역
*&            전기일자 조건은 합계 테이블에 없으므로 적용 안 함(안내 메시지)
*& - 텍스트 : 계정명(SKAT) / 코스트센터명(CSKT) / 기능영역명(TFKBT)
*&            손익센터명(CEPCT) / 세그먼트명(FAGL_SEGMT) / 사업영역명(TGSBT)
*& - 값이 하나도 없는 칼럼은 조회 후 자동으로 숨김 → [레이아웃 변경]에서 표시 가능
*& - 핫스팟 : 전표번호→FB03, 계정→FS00, 코스트센터→KS03, 손익센터→KE53,
*&            금액→FAGLB03
*& - 레이아웃 저장 : 전표 라인 / 계정별 조회를 따로 저장
*& - 참고   : 인터널 오더 / WBS / 적요 / 전표 헤더(입력자·입력일 등)는
*&            FAGLFLEXA 에 없음 (BKPF·BSEG 조인은 속도 때문에 하지 않음)
*&            문서분할을 쓰면 BSEG 1줄이 FAGLFLEXA 여러 줄로 나뉨(합계는 동일)
*& - ※ ECC 패치 수준에 따라 FAGLFLEXA 에 BSCHL(전기키) 등이 없으면
*&     활성화 오류가 남 → 소스에서 해당 필드명을 찾아 그 줄들을 지우면 됨
*&---------------------------------------------------------------------*
*& 변경 이력
*& v1.0  2026-12-06  최초 작성 (ZCOR0690 v1.1 의 FAGLFLEXA 버전)
*&---------------------------------------------------------------------*
REPORT zcor0680.

TABLES: faglflexa.

*----------------------------------------------------------------------*
* 타입
*----------------------------------------------------------------------*
TYPES: BEGIN OF ty_line,                     "전표 라인 (SELECT 필드 순서)
         rldnr     TYPE faglflexa-rldnr,
         rbukrs    TYPE faglflexa-rbukrs,
         ryear     TYPE faglflexa-ryear,
         poper     TYPE faglflexa-poper,
         docnr     TYPE faglflexa-docnr,
         buzei     TYPE faglflexa-buzei,
         docln     TYPE faglflexa-docln,
         budat     TYPE faglflexa-budat,
         bschl     TYPE faglflexa-bschl,
         drcrk     TYPE faglflexa-drcrk,
         racct     TYPE faglflexa-racct,
         cost_elem TYPE faglflexa-cost_elem,
         rcntr     TYPE faglflexa-rcntr,
         rfarea    TYPE faglflexa-rfarea,
         prctr     TYPE faglflexa-prctr,
         segment   TYPE faglflexa-segment,
         rbusa     TYPE faglflexa-rbusa,
         rmvct     TYPE faglflexa-rmvct,
         activ     TYPE faglflexa-activ,
         awtyp     TYPE faglflexa-awtyp,
         hsl       TYPE faglflexa-hsl,
       END OF ty_line.

TYPES: BEGIN OF ty_tot,                      "합계 테이블 (SELECT 필드 순서)
         racct   TYPE faglflext-racct,
         rcntr   TYPE faglflext-rcntr,
         rfarea  TYPE faglflext-rfarea,
         prctr   TYPE faglflext-prctr,
         segment TYPE faglflext-segment,
         rbusa   TYPE faglflext-rbusa,
         hsl01   TYPE faglflext-hsl01,
         hsl02   TYPE faglflext-hsl02,
         hsl03   TYPE faglflext-hsl03,
         hsl04   TYPE faglflext-hsl04,
         hsl05   TYPE faglflext-hsl05,
         hsl06   TYPE faglflext-hsl06,
         hsl07   TYPE faglflext-hsl07,
         hsl08   TYPE faglflext-hsl08,
         hsl09   TYPE faglflext-hsl09,
         hsl10   TYPE faglflext-hsl10,
         hsl11   TYPE faglflext-hsl11,
         hsl12   TYPE faglflext-hsl12,
         hsl13   TYPE faglflext-hsl13,
         hsl14   TYPE faglflext-hsl14,
         hsl15   TYPE faglflext-hsl15,
         hsl16   TYPE faglflext-hsl16,
       END OF ty_tot.

TYPES: BEGIN OF ty_alv,                      "출력 (두 모드 공용)
         rldnr     TYPE faglflexa-rldnr,
         rbukrs    TYPE faglflexa-rbukrs,
         ryear     TYPE faglflexa-ryear,
         poper     TYPE faglflexa-poper,
         docnr     TYPE faglflexa-docnr,
         buzei     TYPE faglflexa-buzei,
         docln     TYPE faglflexa-docln,
         budat     TYPE faglflexa-budat,
         bschl     TYPE faglflexa-bschl,
         drcrk     TYPE faglflexa-drcrk,
         racct     TYPE faglflexa-racct,
         txt50     TYPE skat-txt50,            "계정명
         cost_elem TYPE faglflexa-cost_elem,
         rcntr     TYPE faglflexa-rcntr,
         ktext     TYPE cskt-ktext,            "코스트센터명
         rfarea    TYPE faglflexa-rfarea,
         fkbtx     TYPE tfkbt-fkbtx,           "기능영역명
         prctr     TYPE faglflexa-prctr,
         pctxt     TYPE cepct-ktext,           "손익센터명
         segment   TYPE faglflexa-segment,
         segtx     TYPE fagl_segmt-name,       "세그먼트명
         rbusa     TYPE faglflexa-rbusa,
         gtext     TYPE tgsbt-gtext,           "사업영역명
         rmvct     TYPE faglflexa-rmvct,
         activ     TYPE faglflexa-activ,
         awtyp     TYPE faglflexa-awtyp,
         hsl       TYPE faglflexa-hsl,         "금액 (현지통화)
         waers     TYPE t001-waers,
       END OF ty_alv.

TYPES: BEGIN OF ty_key,                      "텍스트 조회 키
         racct   TYPE faglflexa-racct,
         rcntr   TYPE faglflexa-rcntr,
         rfarea  TYPE faglflexa-rfarea,
         prctr   TYPE faglflexa-prctr,
         segment TYPE faglflexa-segment,
         rbusa   TYPE faglflexa-rbusa,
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

TYPES: BEGIN OF ty_cepct,                    "손익센터명 (유효기간별)
         prctr TYPE cepct-prctr,
         datbi TYPE cepct-datbi,
         ktext TYPE cepct-ktext,
       END OF ty_cepct.

TYPES: BEGIN OF ty_tfkbt,                    "기능영역명
         fkber TYPE tfkbt-fkber,
         fkbtx TYPE tfkbt-fkbtx,
       END OF ty_tfkbt.

TYPES: BEGIN OF ty_segmt,                    "세그먼트명
         segment TYPE fagl_segmt-segment,
         name    TYPE fagl_segmt-name,
       END OF ty_segmt.

TYPES: BEGIN OF ty_tgsbt,                    "사업영역명
         gsber TYPE tgsbt-gsber,
         gtext TYPE tgsbt-gtext,
       END OF ty_tgsbt.

*----------------------------------------------------------------------*
* 전역 데이터
*----------------------------------------------------------------------*
DATA: gt_alv TYPE STANDARD TABLE OF ty_alv,
      gs_alv TYPE ty_alv.

DATA: gt_skat  TYPE SORTED TABLE OF ty_skat  WITH UNIQUE KEY saknr,
      gt_cskt  TYPE SORTED TABLE OF ty_cskt  WITH UNIQUE KEY kostl,
      gt_cepct TYPE SORTED TABLE OF ty_cepct WITH UNIQUE KEY prctr,
      gt_tfkbt TYPE SORTED TABLE OF ty_tfkbt WITH UNIQUE KEY fkber,
      gt_segmt TYPE SORTED TABLE OF ty_segmt WITH UNIQUE KEY segment,
      gt_tgsbt TYPE SORTED TABLE OF ty_tgsbt WITH UNIQUE KEY gsber.

DATA: gt_fcat TYPE lvc_t_fcat,
      gs_fcat TYPE lvc_s_fcat.

DATA: gv_kokrs TYPE tka02-kokrs,             "회사코드의 관리회계영역
      gv_waers TYPE t001-waers.              "회사코드 통화

*----------------------------------------------------------------------*
* 선택화면 (문구는 INITIALIZATION 에서 세팅 → 텍스트요소 불필요)
*   PARAMETERS 는 POSITION POS_LOW 로 SELECT-OPTIONS 입력칸과 줄을 맞춤
*----------------------------------------------------------------------*
SELECTION-SCREEN BEGIN OF BLOCK b01 WITH FRAME TITLE gv_t01.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c01 FOR FIELD p_rldnr.
SELECTION-SCREEN POSITION pos_low.
PARAMETERS p_rldnr TYPE faglflexa-rldnr DEFAULT '0L' MODIF ID req.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c02 FOR FIELD p_bukrs.
SELECTION-SCREEN POSITION pos_low.
PARAMETERS p_bukrs TYPE faglflexa-rbukrs MEMORY ID buk MODIF ID req.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c03 FOR FIELD p_gjahr.
SELECTION-SCREEN POSITION pos_low.
PARAMETERS p_gjahr TYPE faglflexa-ryear DEFAULT sy-datum(4) MODIF ID req.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c04 FOR FIELD s_poper.
SELECT-OPTIONS s_poper FOR faglflexa-poper MODIF ID req.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c05 FOR FIELD s_racct.
SELECT-OPTIONS s_racct FOR faglflexa-racct MODIF ID req.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b01.

SELECTION-SCREEN BEGIN OF BLOCK b02 WITH FRAME TITLE gv_t02.
SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c06 FOR FIELD s_rcntr.
SELECT-OPTIONS s_rcntr FOR faglflexa-rcntr.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c07 FOR FIELD s_rfarea.
SELECT-OPTIONS s_rfarea FOR faglflexa-rfarea.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c08 FOR FIELD s_prctr.
SELECT-OPTIONS s_prctr FOR faglflexa-prctr.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c09 FOR FIELD s_segmt.
SELECT-OPTIONS s_segmt FOR faglflexa-segment.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c10 FOR FIELD s_rbusa.
SELECT-OPTIONS s_rbusa FOR faglflexa-rbusa.
SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN BEGIN OF LINE.
SELECTION-SCREEN COMMENT 1(28) gv_c11 FOR FIELD s_budat.
SELECT-OPTIONS s_budat FOR faglflexa-budat.
SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b02.

SELECTION-SCREEN BEGIN OF LINE.
PARAMETERS p_acct AS CHECKBOX.
SELECTION-SCREEN COMMENT 3(70) gv_c12 FOR FIELD p_acct.
SELECTION-SCREEN END OF LINE.

*----------------------------------------------------------------------*
INITIALIZATION.
*----------------------------------------------------------------------*
  gv_t01 = '조회 조건'.
  gv_t02 = '추가 조건'.
  gv_c01 = '원장'.
  gv_c02 = '회사코드'.
  gv_c03 = '회계연도'.
  gv_c04 = '전기기간'.
  gv_c05 = '계정'.
  gv_c06 = '코스트센터'.
  gv_c07 = '기능영역'.
  gv_c08 = '손익센터'.
  gv_c09 = '세그먼트'.
  gv_c10 = '사업영역'.
  gv_c11 = '전기일자(전표라인만)'.
  gv_c12 = '계정별 조회 (계정+코스트센터+기능영역+손익센터+세그먼트+사업영역 합계)'.

* 전기기간 기본값 : 001 ~ 당월
  CLEAR s_poper.
  s_poper-sign   = 'I'.
  s_poper-option = 'BT'.
  s_poper-low    = '001'.
  CONCATENATE '0' sy-datum+4(2) INTO s_poper-high.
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
    PERFORM check_ledger.
    PERFORM check_bukrs.
    PERFORM check_period.
  ENDIF.

*----------------------------------------------------------------------*
START-OF-SELECTION.
*----------------------------------------------------------------------*
  SELECT SINGLE waers FROM t001 INTO gv_waers WHERE bukrs = p_bukrs.
  IF p_acct = 'X'.
    PERFORM select_acct.
  ELSE.
    PERFORM select_line.
  ENDIF.
  PERFORM select_text.
  PERFORM fill_text.
  PERFORM build_fcat.
  PERFORM hide_empty_columns.
  PERFORM display_alv.

*&---------------------------------------------------------------------*
*& 필수 입력
*&---------------------------------------------------------------------*
FORM check_mandatory.
  IF p_rldnr IS INITIAL.
    MESSAGE '원장을 입력하십시오.' TYPE 'E'.
  ENDIF.
  IF p_bukrs IS INITIAL.
    MESSAGE '회사코드를 입력하십시오.' TYPE 'E'.
  ENDIF.
  IF p_gjahr IS INITIAL.
    MESSAGE '회계연도를 입력하십시오.' TYPE 'E'.
  ENDIF.
  IF s_poper[] IS INITIAL.
    MESSAGE '전기기간을 입력하십시오.' TYPE 'E'.
  ENDIF.
  IF s_racct[] IS INITIAL.
    MESSAGE '계정을 입력하십시오.' TYPE 'E'.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 원장 존재 (T881)
*&---------------------------------------------------------------------*
FORM check_ledger.
  DATA: lv_rldnr TYPE t881-rldnr,
        lv_msg   TYPE string.

  CHECK p_rldnr IS NOT INITIAL.

  SELECT SINGLE rldnr FROM t881 INTO lv_rldnr WHERE rldnr = p_rldnr.
  IF sy-subrc <> 0.
    CONCATENATE '원장' p_rldnr '이(가) 존재하지 않습니다.'
           INTO lv_msg SEPARATED BY space.
    MESSAGE lv_msg TYPE 'E'.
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
*& 전기기간 001 ~ 016
*&---------------------------------------------------------------------*
FORM check_period.
  LOOP AT s_poper.
    IF s_poper-low = '000' OR s_poper-low > '016' OR s_poper-high > '016'.
      MESSAGE '전기기간은 001 ~ 016 사이로 입력하십시오.' TYPE 'E'.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& 전표 라인 조회 : FAGLFLEXA 단독 (조인 없음)
*&   FAGLFLEXA 키 = RCLNT RYEAR DOCNR RLDNR RBUKRS DOCLN
*&   → 연도가 키 앞쪽이라 선택한 연도만 읽음 (BSIS 처럼 여러 해를 읽지 않음)
*&   HSL 은 이미 부호가 들어 있음 (대변 = 마이너스)
*&---------------------------------------------------------------------*
FORM select_line.
  DATA: lt_line TYPE STANDARD TABLE OF ty_line,
        ls_line TYPE ty_line.

  CLEAR gt_alv.

  SELECT rldnr rbukrs ryear poper docnr buzei docln budat bschl drcrk
         racct cost_elem rcntr rfarea prctr segment rbusa
         rmvct activ awtyp hsl
    FROM faglflexa
    INTO TABLE lt_line
   WHERE ryear   = p_gjahr
     AND rldnr   = p_rldnr
     AND rbukrs  = p_bukrs
     AND rrcty   = '0'
     AND rvers   = '001'
     AND poper   IN s_poper
     AND racct   IN s_racct
     AND rcntr   IN s_rcntr
     AND rfarea  IN s_rfarea
     AND prctr   IN s_prctr
     AND segment IN s_segmt
     AND rbusa   IN s_rbusa
     AND budat   IN s_budat.

  IF lt_line IS INITIAL.
    MESSAGE '조회 조건에 해당하는 데이터가 없습니다.' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  SORT lt_line BY poper docnr buzei docln.

  LOOP AT lt_line INTO ls_line.
    CLEAR gs_alv.
    MOVE-CORRESPONDING ls_line TO gs_alv.
    gs_alv-waers = gv_waers.
    APPEND gs_alv TO gt_alv.
  ENDLOOP.
  FREE lt_line.
ENDFORM.

*&---------------------------------------------------------------------*
*& 계정별 조회 : FAGLFLEXT(합계 테이블)
*&   기간별 금액 HSL01~HSL16 중 선택한 기간만 더함 (HSLVT 이월액 제외)
*&   합계 테이블은 차변/대변이 별도 행이고 대변은 이미 마이너스 → 그대로 합산
*&   계정+코스트센터+기능영역+손익센터+세그먼트+사업영역 별 COLLECT
*&---------------------------------------------------------------------*
FORM select_acct.
  DATA: lt_tot   TYPE STANDARD TABLE OF ty_tot,
        ls_tot   TYPE ty_tot,
        lt_fname TYPE STANDARD TABLE OF fieldname,
        lv_fname TYPE fieldname,
        lv_per   TYPE faglflexa-poper,
        lv_per2  TYPE n LENGTH 2.
  FIELD-SYMBOLS <lv_amt> TYPE any.

  CLEAR gt_alv.

* 선택한 기간 → 금액 필드명 (HSL01 ~ HSL16)
  DO 16 TIMES.
    lv_per  = sy-index.
    lv_per2 = sy-index.
    IF lv_per IN s_poper.
      CONCATENATE 'HSL' lv_per2 INTO lv_fname.
      APPEND lv_fname TO lt_fname.
    ENDIF.
  ENDDO.

  SELECT racct rcntr rfarea prctr segment rbusa
         hsl01 hsl02 hsl03 hsl04 hsl05 hsl06 hsl07 hsl08
         hsl09 hsl10 hsl11 hsl12 hsl13 hsl14 hsl15 hsl16
    FROM faglflext
    INTO TABLE lt_tot
   WHERE ryear   = p_gjahr
     AND rldnr   = p_rldnr
     AND rbukrs  = p_bukrs
     AND rrcty   = '0'
     AND rvers   = '001'
     AND racct   IN s_racct
     AND rcntr   IN s_rcntr
     AND rfarea  IN s_rfarea
     AND prctr   IN s_prctr
     AND segment IN s_segmt
     AND rbusa   IN s_rbusa.

  LOOP AT lt_tot INTO ls_tot.
    CLEAR gs_alv.
    gs_alv-rbukrs  = p_bukrs.
    gs_alv-racct   = ls_tot-racct.
    gs_alv-rcntr   = ls_tot-rcntr.
    gs_alv-rfarea  = ls_tot-rfarea.
    gs_alv-prctr   = ls_tot-prctr.
    gs_alv-segment = ls_tot-segment.
    gs_alv-rbusa   = ls_tot-rbusa.
    gs_alv-waers   = gv_waers.
    LOOP AT lt_fname INTO lv_fname.
      ASSIGN COMPONENT lv_fname OF STRUCTURE ls_tot TO <lv_amt>.
      IF sy-subrc = 0.
        gs_alv-hsl = gs_alv-hsl + <lv_amt>.
      ENDIF.
    ENDLOOP.
    COLLECT gs_alv INTO gt_alv.               "같은 조합 → 1행
  ENDLOOP.
  FREE lt_tot.

* 선택 기간 합계가 0 인 조합은 제외
  DELETE gt_alv WHERE hsl = 0.

  IF gt_alv IS INITIAL.
    MESSAGE '조회 조건에 해당하는 데이터가 없습니다.' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 텍스트 조회 (중복 제거 후 FOR ALL ENTRIES)
*&---------------------------------------------------------------------*
FORM select_text.
  DATA: lt_key     TYPE STANDARD TABLE OF ty_key,
        lt_k       TYPE STANDARD TABLE OF ty_key,
        ls_key     TYPE ty_key,
        lt_cskt    TYPE STANDARD TABLE OF ty_cskt,
        ls_cskt    TYPE ty_cskt,
        lt_cepct   TYPE STANDARD TABLE OF ty_cepct,
        ls_cepct   TYPE ty_cepct,
        lv_ktopl   TYPE t001-ktopl,
        lv_keydate TYPE sy-datum.

  CLEAR: gt_skat, gt_cskt, gt_cepct, gt_tfkbt, gt_segmt, gt_tgsbt,
         gv_kokrs.

  SELECT SINGLE ktopl FROM t001  INTO lv_ktopl WHERE bukrs = p_bukrs.
  SELECT SINGLE kokrs FROM tka02 INTO gv_kokrs WHERE bukrs = p_bukrs.

  LOOP AT gt_alv INTO gs_alv.
    ls_key-racct   = gs_alv-racct.
    ls_key-rcntr   = gs_alv-rcntr.
    ls_key-rfarea  = gs_alv-rfarea.
    ls_key-prctr   = gs_alv-prctr.
    ls_key-segment = gs_alv-segment.
    ls_key-rbusa   = gs_alv-rbusa.
    APPEND ls_key TO lt_key.
*   명칭 기준일 = 조회 결과의 가장 늦은 전기일 (전표 라인 모드)
    IF gs_alv-budat > lv_keydate.
      lv_keydate = gs_alv-budat.
    ENDIF.
  ENDLOOP.
  SORT lt_key.
  DELETE ADJACENT DUPLICATES FROM lt_key.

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

* 기능영역명
  lt_k = lt_key.
  SORT lt_k BY rfarea.
  DELETE ADJACENT DUPLICATES FROM lt_k COMPARING rfarea.
  DELETE lt_k WHERE rfarea IS INITIAL.
  IF lt_k IS NOT INITIAL.
    SELECT fkber fkbtx FROM tfkbt INTO TABLE gt_tfkbt
       FOR ALL ENTRIES IN lt_k
     WHERE spras = sy-langu
       AND fkber = lt_k-rfarea.
  ENDIF.

* 손익센터명 (시간종속, 코스트센터명과 같은 규칙)
  lt_k = lt_key.
  SORT lt_k BY prctr.
  DELETE ADJACENT DUPLICATES FROM lt_k COMPARING prctr.
  DELETE lt_k WHERE prctr IS INITIAL.
  IF lt_k IS NOT INITIAL AND gv_kokrs IS NOT INITIAL.
    SELECT prctr datbi ktext FROM cepct INTO TABLE lt_cepct
       FOR ALL ENTRIES IN lt_k
     WHERE spras = sy-langu
       AND kokrs = gv_kokrs
       AND prctr = lt_k-prctr.

    SORT lt_cepct BY prctr ASCENDING datbi ASCENDING.
    LOOP AT lt_cepct INTO ls_cepct WHERE datbi >= lv_keydate.
      INSERT ls_cepct INTO TABLE gt_cepct.   "손익센터별 첫 행만 들어감
    ENDLOOP.
    SORT lt_cepct BY prctr ASCENDING datbi DESCENDING.
    LOOP AT lt_cepct INTO ls_cepct.
      INSERT ls_cepct INTO TABLE gt_cepct.   "이미 있으면 무시(sy-subrc 4)
    ENDLOOP.
  ENDIF.

* 세그먼트명
  lt_k = lt_key.
  SORT lt_k BY segment.
  DELETE ADJACENT DUPLICATES FROM lt_k COMPARING segment.
  DELETE lt_k WHERE segment IS INITIAL.
  IF lt_k IS NOT INITIAL.
    SELECT segment name FROM fagl_segmt INTO TABLE gt_segmt
       FOR ALL ENTRIES IN lt_k
     WHERE langu   = sy-langu
       AND segment = lt_k-segment.
  ENDIF.

* 사업영역명
  lt_k = lt_key.
  SORT lt_k BY rbusa.
  DELETE ADJACENT DUPLICATES FROM lt_k COMPARING rbusa.
  DELETE lt_k WHERE rbusa IS INITIAL.
  IF lt_k IS NOT INITIAL.
    SELECT gsber gtext FROM tgsbt INTO TABLE gt_tgsbt
       FOR ALL ENTRIES IN lt_k
     WHERE spras = sy-langu
       AND gsber = lt_k-rbusa.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 텍스트 매핑
*&---------------------------------------------------------------------*
FORM fill_text.
  DATA: ls_skat  TYPE ty_skat,
        ls_cskt  TYPE ty_cskt,
        ls_cepct TYPE ty_cepct,
        ls_tfkbt TYPE ty_tfkbt,
        ls_segmt TYPE ty_segmt,
        ls_tgsbt TYPE ty_tgsbt.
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

    IF <ls_alv>-rfarea IS NOT INITIAL.
      READ TABLE gt_tfkbt INTO ls_tfkbt WITH TABLE KEY fkber = <ls_alv>-rfarea.
      IF sy-subrc = 0.
        <ls_alv>-fkbtx = ls_tfkbt-fkbtx.
      ENDIF.
    ENDIF.

    IF <ls_alv>-prctr IS NOT INITIAL.
      READ TABLE gt_cepct INTO ls_cepct WITH TABLE KEY prctr = <ls_alv>-prctr.
      IF sy-subrc = 0.
        <ls_alv>-pctxt = ls_cepct-ktext.
      ENDIF.
    ENDIF.

    IF <ls_alv>-segment IS NOT INITIAL.
      READ TABLE gt_segmt INTO ls_segmt
           WITH TABLE KEY segment = <ls_alv>-segment.
      IF sy-subrc = 0.
        <ls_alv>-segtx = ls_segmt-name.
      ENDIF.
    ENDIF.

    IF <ls_alv>-rbusa IS NOT INITIAL.
      READ TABLE gt_tgsbt INTO ls_tgsbt WITH TABLE KEY gsber = <ls_alv>-rbusa.
      IF sy-subrc = 0.
        <ls_alv>-gtext = ls_tgsbt-gtext.
      ENDIF.
    ENDIF.
  ENDLOOP.

  IF p_acct = 'X'.
    SORT gt_alv BY racct rcntr rfarea prctr segment rbusa.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 필드카탈로그 (REF_TABLE/REF_FIELD → ALV 가 변환루틴·편집형식 적용)
*&---------------------------------------------------------------------*
FORM build_fcat.
  CLEAR gt_fcat.

  IF p_acct = 'X'.
*   계정별 조회 (FAGLFLEXT 합계)
    PERFORM add_fcat USING 'RBUKRS'    'FAGLFLEXA'  'RBUKRS'  '회사코드'     ' '.
    PERFORM add_fcat USING 'RACCT'     'FAGLFLEXA'  'RACCT'   '계정'         'X'.
    PERFORM add_fcat USING 'TXT50'     'SKAT'       'TXT50'   '계정명'       ' '.
    PERFORM add_fcat USING 'RCNTR'     'FAGLFLEXA'  'RCNTR'   '코스트센터'   'X'.
    PERFORM add_fcat USING 'KTEXT'     'CSKT'       'KTEXT'   '코스트센터명' ' '.
    PERFORM add_fcat USING 'RFAREA'    'FAGLFLEXA'  'RFAREA'  '기능영역'     ' '.
    PERFORM add_fcat USING 'FKBTX'     'TFKBT'      'FKBTX'   '기능영역명'   ' '.
    PERFORM add_fcat USING 'PRCTR'     'FAGLFLEXA'  'PRCTR'   '손익센터'     'X'.
    PERFORM add_fcat USING 'PCTXT'     'CEPCT'      'KTEXT'   '손익센터명'   ' '.
    PERFORM add_fcat USING 'SEGMENT'   'FAGLFLEXA'  'SEGMENT' '세그먼트'     ' '.
    PERFORM add_fcat USING 'SEGTX'     'FAGL_SEGMT' 'NAME'    '세그먼트명'   ' '.
    PERFORM add_fcat USING 'RBUSA'     'FAGLFLEXA'  'RBUSA'   '사업영역'     ' '.
    PERFORM add_fcat USING 'GTEXT'     'TGSBT'      'GTEXT'   '사업영역명'   ' '.
    PERFORM add_fcat USING 'HSL'       'FAGLFLEXA'  'HSL'     '금액'         'X'.
    PERFORM add_fcat USING 'WAERS'     'T001'       'WAERS'   '통화'         ' '.
  ELSE.
*   전표 라인 단위 (FAGLFLEXA)
    PERFORM add_fcat USING 'RLDNR'     'FAGLFLEXA'  'RLDNR'   '원장'         ' '.
    PERFORM set_hidden USING 'RLDNR'.        "조회 조건으로 1개만 → 최초 숨김
    PERFORM add_fcat USING 'RBUKRS'    'FAGLFLEXA'  'RBUKRS'  '회사코드'     ' '.
    PERFORM add_fcat USING 'RYEAR'     'FAGLFLEXA'  'RYEAR'   '연도'         ' '.
    PERFORM add_fcat USING 'POPER'     'FAGLFLEXA'  'POPER'   '기간'         ' '.
    PERFORM add_fcat USING 'DOCNR'     'FAGLFLEXA'  'DOCNR'   '전표번호'     'X'.
    PERFORM add_fcat USING 'BUZEI'     'FAGLFLEXA'  'BUZEI'   '항목'         ' '.
    PERFORM add_fcat USING 'DOCLN'     'FAGLFLEXA'  'DOCLN'   '원장라인'     ' '.
    PERFORM add_fcat USING 'BUDAT'     'FAGLFLEXA'  'BUDAT'   '전기일'       ' '.
    PERFORM add_fcat USING 'BSCHL'     'FAGLFLEXA'  'BSCHL'   '전기키'       ' '.
    PERFORM add_fcat USING 'DRCRK'     'FAGLFLEXA'  'DRCRK'   '차대'         ' '.
    PERFORM add_fcat USING 'RACCT'     'FAGLFLEXA'  'RACCT'   '계정'         'X'.
    PERFORM add_fcat USING 'TXT50'     'SKAT'       'TXT50'   '계정명'       ' '.
    PERFORM add_fcat USING 'COST_ELEM' 'FAGLFLEXA'  'COST_ELEM' '원가요소'   ' '.
    PERFORM add_fcat USING 'RCNTR'     'FAGLFLEXA'  'RCNTR'   '코스트센터'   'X'.
    PERFORM add_fcat USING 'KTEXT'     'CSKT'       'KTEXT'   '코스트센터명' ' '.
    PERFORM add_fcat USING 'RFAREA'    'FAGLFLEXA'  'RFAREA'  '기능영역'     ' '.
    PERFORM add_fcat USING 'FKBTX'     'TFKBT'      'FKBTX'   '기능영역명'   ' '.
    PERFORM add_fcat USING 'PRCTR'     'FAGLFLEXA'  'PRCTR'   '손익센터'     'X'.
    PERFORM add_fcat USING 'PCTXT'     'CEPCT'      'KTEXT'   '손익센터명'   ' '.
    PERFORM add_fcat USING 'SEGMENT'   'FAGLFLEXA'  'SEGMENT' '세그먼트'     ' '.
    PERFORM add_fcat USING 'SEGTX'     'FAGL_SEGMT' 'NAME'    '세그먼트명'   ' '.
    PERFORM add_fcat USING 'RBUSA'     'FAGLFLEXA'  'RBUSA'   '사업영역'     ' '.
    PERFORM add_fcat USING 'GTEXT'     'TGSBT'      'GTEXT'   '사업영역명'   ' '.
    PERFORM add_fcat USING 'RMVCT'     'FAGLFLEXA'  'RMVCT'   '거래유형'     ' '.
    PERFORM add_fcat USING 'ACTIV'     'FAGLFLEXA'  'ACTIV'   '업무거래'     ' '.
    PERFORM add_fcat USING 'AWTYP'     'FAGLFLEXA'  'AWTYP'   '참조절차'     ' '.
    PERFORM add_fcat USING 'HSL'       'FAGLFLEXA'  'HSL'     '금액'         'X'.
    PERFORM add_fcat USING 'WAERS'     'T001'       'WAERS'   '통화'         ' '.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 필드카탈로그 1줄 (금액은 통화키 참조 + 합계)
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
  IF pv_field = 'HSL'.
    gs_fcat-cfieldname = 'WAERS'.
    gs_fcat-do_sum     = 'X'.
  ENDIF.
  APPEND gs_fcat TO gt_fcat.
ENDFORM.

*&---------------------------------------------------------------------*
*& 최초 실행 시 숨김 컬럼 (사용자가 [레이아웃 변경]에서 표시·저장 가능)
*&---------------------------------------------------------------------*
FORM set_hidden USING pv_field TYPE c.
  FIELD-SYMBOLS <ls_fcat> TYPE lvc_s_fcat.

  READ TABLE gt_fcat ASSIGNING <ls_fcat> WITH KEY fieldname = pv_field.
  IF sy-subrc = 0.
    <ls_fcat>-no_out = 'X'.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& 값이 하나도 없는 칼럼 숨김 (금액·통화 제외)
*&   칼럼마다 첫 번째 값이 나오면 바로 다음 칼럼으로 넘어감
*&   → 실제로 비어 있는 칼럼만 전체 행을 훑음
*&---------------------------------------------------------------------*
FORM hide_empty_columns.
  DATA lv_found TYPE c LENGTH 1.
  FIELD-SYMBOLS: <ls_fcat> TYPE lvc_s_fcat,
                 <ls_alv>  TYPE ty_alv,
                 <lv_val>  TYPE any.

  LOOP AT gt_fcat ASSIGNING <ls_fcat>.
    CHECK <ls_fcat>-fieldname <> 'HSL'
      AND <ls_fcat>-fieldname <> 'WAERS'
      AND <ls_fcat>-no_out IS INITIAL.

    CLEAR lv_found.
    LOOP AT gt_alv ASSIGNING <ls_alv>.
      ASSIGN COMPONENT <ls_fcat>-fieldname OF STRUCTURE <ls_alv> TO <lv_val>.
      IF sy-subrc = 0 AND <lv_val> IS NOT INITIAL.
        lv_found = 'X'.
        EXIT.
      ENDIF.
    ENDLOOP.

    IF lv_found IS INITIAL.
      <ls_fcat>-no_out = 'X'.
    ENDIF.
  ENDLOOP.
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

* 합계 테이블에는 전기일이 없으므로 계정별 조회에서는 전기일자 조건 미적용
  IF p_acct = 'X' AND s_budat[] IS NOT INITIAL.
    MESSAGE '계정별 조회에서는 전기일자 조건이 적용되지 않습니다.'
            TYPE 'S' DISPLAY LIKE 'W'.
  ENDIF.

  DESCRIBE TABLE gt_alv LINES lv_cnt.
  WRITE lv_cnt TO lv_cnt_c LEFT-JUSTIFIED.
  IF p_acct = 'X'.
    CONCATENATE '계정별 조회 (FAGLFLEXT 합계) :' lv_cnt_c '건'
           INTO lv_title SEPARATED BY space.
  ELSE.
    CONCATENATE '전표 라인 단위 조회 (FAGLFLEXA) :' lv_cnt_c '건'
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
  DATA ls_alv TYPE ty_alv.

  CHECK r_ucomm = '&IC1'.
  READ TABLE gt_alv INTO ls_alv INDEX rs_selfield-tabindex.
  CHECK sy-subrc = 0.

  CASE rs_selfield-fieldname.
    WHEN 'DOCNR'.                                  "전표 → FB03
      CHECK ls_alv-docnr IS NOT INITIAL.
      SET PARAMETER ID 'BUK' FIELD ls_alv-rbukrs.
      SET PARAMETER ID 'BLN' FIELD ls_alv-docnr.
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

    WHEN 'PRCTR'.                                  "손익센터 → KE53
      CHECK ls_alv-prctr IS NOT INITIAL.
      SET PARAMETER ID 'CAC' FIELD gv_kokrs.
      SET PARAMETER ID 'PRC' FIELD ls_alv-prctr.
      PERFORM call_tcode USING 'KE53'.

    WHEN 'HSL'.                                    "금액 → 계정 잔액(New GL)
      CHECK ls_alv-racct IS NOT INITIAL.
      SET PARAMETER ID 'SAK' FIELD ls_alv-racct.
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

  CALL FUNCTION 'AUTHORITY_CHECK_TCODE'
    EXPORTING
      tcode  = lv_tcode
    EXCEPTIONS
      ok     = 0
      not_ok = 2
      OTHERS = 3.
  IF sy-subrc <> 0.
    CONCATENATE '트랜잭션' lv_tcode '실행 권한이 없습니다.'
           INTO lv_msg SEPARATED BY space.
    MESSAGE lv_msg TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  CALL TRANSACTION lv_tcode AND SKIP FIRST SCREEN.
ENDFORM.
