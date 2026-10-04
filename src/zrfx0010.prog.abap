*&---------------------------------------------------------------------*
*& Program ID       : ZRFX0010
*& Title            : 외환차손 원천추적
*& Create date      : 2026.09.24
*& Creator          : DANDYRAK
*& T_Code           : ZRFX0010
*&---------------------------------------------------------------------*
*& Change History.
*&---------------------------------------------------------------------*
*& Change No.     Date         Developer     Description(Reason).
*&---------------------------------------------------------------------*
*&     N       2026.09.24      DANDYRAK           Create.
*&---------------------------------------------------------------------*

INCLUDE zrfx0010_top                             .  " Global Data
INCLUDE zrfx0010_scr                             .  " Selection Screen
INCLUDE zrfx0010_o01                             .  " PBO-Modules
INCLUDE zrfx0010_i01                             .  " PAI-Modules
INCLUDE zrfx0010_f01                             .  " FORM-Routines

INITIALIZATION.
  PERFORM f_init.

START-OF-SELECTION.
  PERFORM f_select_fx.
  PERFORM f_select_doclines.
  PERFORM f_select_cleared.
  PERFORM f_select_attr.
  PERFORM f_select_paseg.
  PERFORM f_build_alv.

END-OF-SELECTION.
  PERFORM f_display_alv.
