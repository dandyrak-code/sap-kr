*&---------------------------------------------------------------------*
*& Include Z_CONFIG_EXPORT_TOP                      - Report Z_CONFIG_EXPORT
*&---------------------------------------------------------------------*
REPORT z_config_export.

TABLES: dd02l, df14l.

CONSTANTS: c_lang_ko TYPE sy-langu VALUE '3',
           c_lang_en TYPE sy-langu VALUE 'E'.

TYPES: BEGIN OF ty_table,
         tabname  TYPE dd02l-tabname,
         text_ko  TYPE as4text,
         text_en  TYPE as4text,
         contflag TYPE dd02l-contflag,
         clidep   TYPE dd02l-clidep,
         devclass TYPE tadir-devclass,
         ps_posid TYPE df14l-ps_posid,
         origin   TYPE char6,
         rows_tot TYPE i,
         rows_exp TYPE i,
         status   TYPE char10,
         message  TYPE char120,
       END OF ty_table.

DATA: gt_table TYPE STANDARD TABLE OF ty_table WITH DEFAULT KEY.

DATA: gt_field_csv TYPE string_table,
      gt_rel_csv   TYPE string_table,
      gt_files     TYPE string_table.

DATA: go_zip       TYPE REF TO cl_abap_zip,
      gv_zip_files TYPE i,
      gv_part      TYPE i,
      gv_base      TYPE string,
      gv_start     TYPE timestampl.

CLASS lcl_csv DEFINITION.
  PUBLIC SECTION.
    CLASS-METHODS esc
      IMPORTING iv_val        TYPE any
      RETURNING VALUE(rv_val) TYPE string.
ENDCLASS.
