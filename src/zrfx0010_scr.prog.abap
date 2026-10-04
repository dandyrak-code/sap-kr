*&---------------------------------------------------------------------*
*& Include          ZRFX0010_SCR
*&---------------------------------------------------------------------*

SELECTION-SCREEN BEGIN OF BLOCK b01 WITH FRAME TITLE TEXT-t01.
  PARAMETERS: p_bukrs TYPE bukrs OBLIGATORY.                            " 회사코드
  SELECT-OPTIONS: s_hkont FOR bseg-hkont MATCHCODE OBJECT sako
                          OBLIGATORY.                                   " FI계정(외환차손익) From~To
  PARAMETERS: p_gjahr TYPE gjahr OBLIGATORY DEFAULT sy-datum(4).        " 회계연도
  SELECT-OPTIONS: s_poper FOR acdoca-poper OBLIGATORY.                  " 전기기간(월) From~To
SELECTION-SCREEN END OF BLOCK b01.
