*&---------------------------------------------------------------------*
*& Include          ZRCO0010_SCR
*&---------------------------------------------------------------------*

SELECTION-SCREEN BEGIN OF BLOCK b01 WITH FRAME TITLE TEXT-t01.
  PARAMETERS: p_bukrs TYPE bukrs OBLIGATORY,                            " 회사코드
              p_gjahr TYPE gjahr OBLIGATORY DEFAULT sy-datum(4).        " 회계연도

  SELECTION-SCREEN SKIP 1.
  PARAMETERS: p_ist TYPE c RADIOBUTTON GROUP rb1 DEFAULT 'X',           " 실적
              p_pln TYPE c RADIOBUTTON GROUP rb1.                       " 계획
  PARAMETERS: p_versn TYPE versn DEFAULT '000'.                         " 버전
SELECTION-SCREEN END OF BLOCK b01.

SELECTION-SCREEN BEGIN OF BLOCK b02 WITH FRAME TITLE TEXT-t02.
  SELECT-OPTIONS: s_kostl FOR csks-kostl,                               " 코스트센터
                  s_kstar FOR cosp-kstar.                                " 원가요소
SELECTION-SCREEN END OF BLOCK b02.
