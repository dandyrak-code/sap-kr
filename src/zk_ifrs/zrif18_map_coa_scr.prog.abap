*&---------------------------------------------------------------------*
*& Include          ZRIF18_MAP_COA_SCR
*&---------------------------------------------------------------------*

SELECTION-SCREEN BEGIN OF BLOCK b01 WITH FRAME TITLE TEXT-t01.
  PARAMETERS: p_file  TYPE rlgrap-filename LOWER CASE,        " 엑셀 파일(.xlsx)
              p_sheet TYPE char31 LOWER CASE.                 " 시트명(공란 = 첫 시트)
SELECTION-SCREEN END OF BLOCK b01.

SELECTION-SCREEN BEGIN OF BLOCK b02 WITH FRAME TITLE TEXT-t02.
  PARAMETERS: p_test RADIOBUTTON GROUP mod DEFAULT 'X',       " 검증만
              p_upd  RADIOBUTTON GROUP mod,                   " DB 반영
              p_tmpl RADIOBUTTON GROUP mod.                   " 템플릿 다운로드
SELECTION-SCREEN END OF BLOCK b02.

SELECTION-SCREEN BEGIN OF BLOCK b03 WITH FRAME TITLE TEXT-t03.
  PARAMETERS: p_modi RADIOBUTTON GROUP rep DEFAULT 'X',       " 추가/변경
              p_repl RADIOBUTTON GROUP rep.                   " 계정과목표 단위 전체 교체
SELECTION-SCREEN END OF BLOCK b03.
