*&---------------------------------------------------------------------*
*& Program ID       : ZRIF18_MAP_COA
*& Title            : IFRS18 계정 매핑 엑셀 업로드 (ZTIF18_MAP)
*& Create date      : 2026.09.28
*& Creator          : DANDYRAK
*& T_Code           : ZRIF18_MAP_COA
*&---------------------------------------------------------------------*
*& Change History.
*&---------------------------------------------------------------------*
*& Change No.     Date         Developer     Description(Reason).
*&---------------------------------------------------------------------*
*&     N       2026.09.28      DANDYRAK           Create.
*&     1       2026.10.04      DANDYRAK           Rename ZRIF0010 -> ZRIF18_MAP_COA.
*&---------------------------------------------------------------------*

INCLUDE zrif18_map_coa_top                       .  " Global Data
INCLUDE zrif18_map_coa_scr                       .  " Selection Screen
INCLUDE zrif18_map_coa_f01                       .  " FORM-Routines

AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_file.
  PERFORM f_f4_file.

START-OF-SELECTION.
  IF p_tmpl = abap_true.
    PERFORM f_download_template.
  ELSE.
    PERFORM f_read_excel.
    PERFORM f_validate.
    IF p_upd = abap_true.
      PERFORM f_update.
    ENDIF.
    PERFORM f_display.
  ENDIF.
