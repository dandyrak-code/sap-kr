*&---------------------------------------------------------------------*
*& Program ID       : Z_CONFIG_EXPORT
*& Title            : 설정(Config) 테이블 일괄 추출
*& Create date      : 2026.09.27
*& Creator          : DANDYRAK
*&---------------------------------------------------------------------*
*& Change History.
*&---------------------------------------------------------------------*
*& Change No.     Date         Developer     Description(Reason).
*&---------------------------------------------------------------------*
*&     N       2026.09.27      DANDYRAK           Create.
*&---------------------------------------------------------------------*

INCLUDE z_config_export_top                      .  " Global Data
INCLUDE z_config_export_scr                      .  " Selection Screen
INCLUDE z_config_export_f01                      .  " FORM-Routines

INITIALIZATION.
  PERFORM f_init.

AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_pcdir.
  PERFORM f_f4_pcdir.

AT SELECTION-SCREEN.
  PERFORM f_check_screen.

START-OF-SELECTION.
  PERFORM f_collect_tables.
  IF p_mexp = abap_true.
    PERFORM f_export.
  ELSEIF p_cnt = abap_true.
    PERFORM f_count_rows.
  ENDIF.

END-OF-SELECTION.
  PERFORM f_show_list.
