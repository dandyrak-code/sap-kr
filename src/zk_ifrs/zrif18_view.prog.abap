*&---------------------------------------------------------------------*
*& Program ID       : ZRIF18_VIEW
*& Title            : IFRS18 CDS 뷰 조회 (SE16N 이동)
*& Create date      : 2026.10.04
*& Creator          : DANDYRAK
*& T_Code           : ZRIF18_VIEW
*&---------------------------------------------------------------------*
*& Change History.
*&---------------------------------------------------------------------*
*& Change No.     Date         Developer     Description(Reason).
*&---------------------------------------------------------------------*
*&     N       2026.10.04      DANDYRAK           Create.
*&---------------------------------------------------------------------*

INCLUDE zrif18_view_top                          .  " Global Data
INCLUDE zrif18_view_scr                          .  " Selection Screen
INCLUDE zrif18_view_f01                          .  " FORM-Routines

START-OF-SELECTION.
  PERFORM f_get_view.
  IF p_se16n = abap_true.
    PERFORM f_call_se16n.
  ELSE.
    PERFORM f_display_alv.
  ENDIF.
