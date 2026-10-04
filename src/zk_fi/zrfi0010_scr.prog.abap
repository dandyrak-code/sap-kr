*&---------------------------------------------------------------------*
*& Include          ZRFI0010_SCR
*&---------------------------------------------------------------------*

SELECTION-SCREEN BEGIN OF BLOCK b01 WITH FRAME TITLE TEXT-t01.
  PARAMETERS: p_bukrs TYPE acdoca-rbukrs OBLIGATORY,                     " 회사코드
              p_gjahr TYPE acdoca-gjahr  OBLIGATORY DEFAULT sy-datum(4). " 회계연도
  SELECT-OPTIONS: s_poper FOR acdoca-poper OBLIGATORY,                   " 전기기간(월)
                  s_racct FOR acdoca-racct OBLIGATORY.                   " 계정
SELECTION-SCREEN END OF BLOCK b01.

SELECTION-SCREEN BEGIN OF BLOCK b02 WITH FRAME TITLE TEXT-t02.
  SELECT-OPTIONS: s_rcntr FOR acdoca-rcntr,                              " 코스트센터
                  s_aufnr FOR acdoca-aufnr,                              " 오더
                  s_posid FOR prps-posid.                                " WBS요소
SELECTION-SCREEN END OF BLOCK b02.
