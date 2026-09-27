*&---------------------------------------------------------------------*
*& Include          Z_CONFIG_EXPORT_SCR
*&---------------------------------------------------------------------*

SELECTION-SCREEN BEGIN OF BLOCK b01 WITH FRAME TITLE TEXT-t01.
  SELECT-OPTIONS: s_comp  FOR df14l-ps_posid,                 " 애플리케이션 컴포넌트
                  s_class FOR dd02l-contflag,                 " 납품 클래스
                  s_tabnm FOR dd02l-tabname,                  " 테이블명
                  s_addtb FOR dd02l-tabname NO INTERVALS.     " 추가 테이블
  PARAMETERS: p_text AS CHECKBOX DEFAULT 'X'.                 " 텍스트 테이블 자동 포함
SELECTION-SCREEN END OF BLOCK b01.

SELECTION-SCREEN BEGIN OF BLOCK b02 WITH FRAME TITLE TEXT-t02.
  PARAMETERS: p_mlist RADIOBUTTON GROUP mod DEFAULT 'X',      " 목록만 조회
              p_mexp  RADIOBUTTON GROUP mod.                  " 추출 실행
  PARAMETERS: p_cnt    AS CHECKBOX,                           " 목록 조회 시 건수
              p_maxrow TYPE i DEFAULT 50000,                  " 테이블당 최대 건수(0=무제한)
              p_zipn   TYPE i DEFAULT 1000.                   " ZIP당 최대 테이블 수
SELECTION-SCREEN END OF BLOCK b02.

SELECTION-SCREEN BEGIN OF BLOCK b03 WITH FRAME TITLE TEXT-t03.
  PARAMETERS: p_pc  RADIOBUTTON GROUP out DEFAULT 'X',        " PC 다운로드
              p_srv RADIOBUTTON GROUP out.                    " 서버 저장
  PARAMETERS: p_pcdir  TYPE char255 LOWER CASE DEFAULT 'C:\temp\',
              p_srvdir TYPE char255 LOWER CASE DEFAULT '/tmp/'.
SELECTION-SCREEN END OF BLOCK b03.
