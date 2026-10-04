*&---------------------------------------------------------------------*
*& Include ZRIF18_MAP_COA_TOP                       - Report ZRIF18_MAP_COA
*&---------------------------------------------------------------------*
REPORT zrif18_map_coa.

" 엑셀 열 순서: A 계정과목표 / B 회사코드 / C 구계정 / D 신계정 / E IFRS18 분류 / F 적용일 / G 비고
TYPES: BEGIN OF ty_row,
         light      TYPE char1,          " 3 녹색 / 2 노랑 / 1 빨강
         rowno      TYPE i,              " 엑셀 행번호(0 = DB에만 있는 행)
         action     TYPE char6,          " NEW / CHANGE / SAME / DELETE
         ktopl      TYPE ktopl,
         bukrs      TYPE bukrs,
         saknr_old  TYPE saknr,
         old_txt    TYPE txt20_skat,
         saknr_new  TYPE saknr,
         new_txt    TYPE txt20_skat,
         ifrs18_cat TYPE char12,
         datab      TYPE dats,
         remark     TYPE char100,
         status     TYPE char5,
         message    TYPE char200,
       END OF ty_row.

DATA: gt_row    TYPE STANDARD TABLE OF ty_row WITH DEFAULT KEY,
      gv_result TYPE string.                     " 반영 결과(ALV 머리글)

" 템플릿 열(엑셀 머리글 = 필드명)
TYPES: BEGIN OF ty_tmpl,
         ktopl      TYPE string,
         bukrs      TYPE string,
         saknr_old  TYPE string,
         saknr_new  TYPE string,
         ifrs18_cat TYPE string,
         datab      TYPE string,
         remark     TYPE string,
       END OF ty_tmpl.

TYPES: BEGIN OF ty_key,
         ktopl     TYPE ktopl,
         bukrs     TYPE bukrs,
         saknr_old TYPE saknr,
         saknr_new TYPE saknr,
         rowno     TYPE i,
       END OF ty_key.

CONSTANTS: c_tabname     TYPE tabname VALUE 'ZTIF18_MAP',
           c_status_ok   TYPE char5 VALUE 'OK',
           c_status_warn TYPE char5 VALUE 'WARN',
           c_status_err  TYPE char5 VALUE 'ERROR'.
