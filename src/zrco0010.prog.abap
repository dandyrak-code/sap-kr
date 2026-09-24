*&---------------------------------------------------------------------*
*& Program ID       : ZRCO0010
*& Title            : 코스트센터 원가 조회 (COSP 기반)
*& Create date      : 2026.09.24
*& Creator          : DANDYRAK
*& T_Code           : ZRCO0010
*&---------------------------------------------------------------------*
*& Change History.
*&---------------------------------------------------------------------*
*& Change No.     Date         Developer     Description(Reason).
*&---------------------------------------------------------------------*
*&     N       2026.09.24      DANDYRAK           Create.
*&---------------------------------------------------------------------*

INCLUDE zrco0010_top                             .  " Global Data
INCLUDE zrco0010_scr                             .  " Selection Screen
INCLUDE zrco0010_o01                             .  " PBO-Modules
INCLUDE zrco0010_i01                             .  " PAI-Modules
INCLUDE zrco0010_f01                             .  " FORM-Routines

INITIALIZATION.
  PERFORM f_init.

START-OF-SELECTION.
  PERFORM f_get_kokrs.
  PERFORM f_get_ktopl.
  PERFORM f_select_cosp.
  PERFORM f_build_alv.

END-OF-SELECTION.
  PERFORM f_display_alv.
