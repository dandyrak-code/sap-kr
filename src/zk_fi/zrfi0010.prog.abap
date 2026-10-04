**&---------------------------------------------------------------------*
*& Program ID       : ZRFI0010
*& Title            : 비용 리포트 (ACDOCA 기반)
*& Create date      : 2026.09.22
*& Creator          : GIONE5188
*& T_Code           : ZRFI0010
*&---------------------------------------------------------------------*
*& Change History.
*&---------------------------------------------------------------------*
*& Change No.     Date         Developer     Description(Reason).
*&---------------------------------------------------------------------*
*&     N       2026.09.22      GIONE5188           Create.
*&---------------------------------------------------------------------*

INCLUDE zrfi0010_top                            .  " Global Data
INCLUDE zrfi0010_scr                            .  " Selection Screen
INCLUDE zrfi0010_cls                            .  " Local Class
INCLUDE zrfi0010_o01                            .  " PBO-Modules
INCLUDE zrfi0010_i01                            .  " PAI-Modules
INCLUDE zrfi0010_f01                            .  " FORM-Routines

INITIALIZATION.
  PERFORM f_init.                                  " 전기기간 기본값

AT SELECTION-SCREEN.
  PERFORM conversion_exit.                         " 전기기간 변환

AT SELECTION-SCREEN OUTPUT.


START-OF-SELECTION.
  PERFORM f_convert_wbs.                           " WBS요소 내부번호 전환
  PERFORM f_select_acdoca.                         " ACDOCA 메인 조회
  PERFORM f_select_text.                           " T001 / SKAT / CSKT / PRPS 조회
  PERFORM f_build_output.                          " 년월 조립, 텍스트 매핑, ALPHA 변환

END-OF-SELECTION.

  CALL SCREEN 0100.
