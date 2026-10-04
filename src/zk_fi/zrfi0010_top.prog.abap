*&---------------------------------------------------------------------*
*& Include ZRFI0010_TOP                             - Report ZRFI0010
*&---------------------------------------------------------------------*
REPORT zrfi0010.

" 선택화면 selection screen 에서 변수를 선언할 때 참조할 테이블
TABLES: acdoca, prps, skat, cskt.

" 프로그램 내에서 절대 변하지 않는 상수 선언, 하드코딩 방지용
CONSTANTS : c_rldnr TYPE acdoca-rldnr VALUE '0L',      " 원장 (0L은 sap 주원장 고정 값)
            c_kokrs TYPE csks-kokrs   VALUE 'K100'.    " 관리회계 영역 고정값

" 어떤 모양의 바구니를 만들지 틀 정의
TYPES: BEGIN OF ty_acdoca,
         rbukrs     TYPE acdoca-rbukrs,
         gjahr      TYPE acdoca-gjahr,
         poper      TYPE acdoca-poper,
         rbusa      TYPE acdoca-rbusa,
         prctr      TYPE acdoca-prctr,
         racct      TYPE acdoca-racct,
         rcntr      TYPE acdoca-rcntr,
         aufnr      TYPE acdoca-aufnr,
         matnr      TYPE acdoca-matnr,
         ps_psp_pnr TYPE acdoca-ps_psp_pnr,
         hsl        TYPE acdoca-hsl,
         rhcur      TYPE acdoca-rhcur,
       END OF ty_acdoca.

" 위에서 만든 틀 ty_acdoca을 바탕으로 실제 데이터를 담을 인터널 테이블을 선언
DATA: gt_acdoca TYPE TABLE OF ty_acdoca, " 표 형태의 바구니(여러줄)
      gs_acdoca TYPE ty_acdoca.          " 작업 영역 work area : 한줄씩 꺼내볼때 쓰는 임시 바구니

TYPES: BEGIN OF ty_alv,
         zyearmon TYPE char7,           " 년월 (YYYY/MM)
         rbukrs   TYPE acdoca-rbukrs,   " 회사코드
         rbusa    TYPE acdoca-rbusa,    " 사업영역
         prctr    TYPE acdoca-prctr,    " 손익센터
         racct    TYPE acdoca-racct,    " 계정
         txt50    TYPE skat-txt50,      " 계정명
         rcntr    TYPE acdoca-rcntr,    " 코스트센터
         ktext    TYPE cskt-ktext,      " 코스트센터명
         aufnr    TYPE acdoca-aufnr,    " 오더
         matnr    TYPE acdoca-matnr,    " 자재코드
         posid    TYPE prps-posid,      " WBS
         post1    TYPE prps-post1,      " WBS명
         hsl      TYPE acdoca-hsl,      " 금액(현지통화)
         rhcur    TYPE acdoca-rhcur,    " 통화키
       END OF ty_alv.

DATA: gt_alv TYPE TABLE OF ty_alv,
      gs_alv TYPE ty_alv.

" 텍스트 매핑용
TYPES: BEGIN OF ty_skat,
         saknr TYPE skat-saknr,
         txt50 TYPE skat-txt50,
       END OF ty_skat.

TYPES: BEGIN OF ty_cskt,
         kostl TYPE cskt-kostl,
         ktext TYPE cskt-ktext,
       END OF ty_cskt.

TYPES: BEGIN OF ty_prps,
         posid TYPE prps-posid,
         post1 TYPE prps-post1,
         pspnr TYPE prps-pspnr,
       END OF ty_prps.

" sorted table : 일반 테이블과 달리 특정 키를 기준으로 항상 정렬된 상태를 유지하는 바구니이다
" 나중에 read table로 데이터를 찾을 때, 일반 테이블보다 검색 속도가 압도적으로 빠르다
DATA: gt_skat TYPE SORTED TABLE OF ty_skat WITH UNIQUE KEY saknr,
      gt_cskt TYPE SORTED TABLE OF ty_cskt WITH UNIQUE KEY kostl,
      gt_prps TYPE SORTED TABLE OF ty_prps WITH UNIQUE KEY pspnr.

DATA: go_docking TYPE REF TO cl_gui_docking_container,
      go_alv     TYPE REF TO cl_gui_alv_grid.

DATA : gt_fcat   TYPE lvc_t_fcat,
       gs_fcat   TYPE lvc_s_fcat,
       gs_layout TYPE lvc_s_layo.

DATA : ok_code TYPE sy-ucomm.

" 내부 번호 PSPNR를 담을 RANGE 변수 정의
DATA: lr_pspnr TYPE RANGE OF prps-pspnr.
