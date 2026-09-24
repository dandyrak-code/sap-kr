*&---------------------------------------------------------------------*
*& Include ZRCO0010_TOP                             - Report ZRCO0010
*&---------------------------------------------------------------------*
REPORT zrco0010.

TABLES: cosp, csks, cskt, tka02, t001, skat.

CONSTANTS: c_wrttp_ist TYPE cosp-wrttp VALUE '04',   " 실적
           c_wrttp_pln TYPE cosp-wrttp VALUE '01'.   " 계획

TYPES: BEGIN OF ty_cosp,
         bukrs  TYPE cosp-bukrs,
         objnr  TYPE cosp-objnr,
         gjahr  TYPE cosp-gjahr,
         wrttp  TYPE cosp-wrttp,
         versn  TYPE cosp-versn,
         kstar  TYPE cosp-kstar,
         twaer  TYPE cosp-twaer,
         wkg001 TYPE cosp-wkg001,
         wkg002 TYPE cosp-wkg002,
         wkg003 TYPE cosp-wkg003,
         wkg004 TYPE cosp-wkg004,
         wkg005 TYPE cosp-wkg005,
         wkg006 TYPE cosp-wkg006,
         wkg007 TYPE cosp-wkg007,
         wkg008 TYPE cosp-wkg008,
         wkg009 TYPE cosp-wkg009,
         wkg010 TYPE cosp-wkg010,
         wkg011 TYPE cosp-wkg011,
         wkg012 TYPE cosp-wkg012,
         wkg013 TYPE cosp-wkg013,
         wkg014 TYPE cosp-wkg014,
         wkg015 TYPE cosp-wkg015,
         wkg016 TYPE cosp-wkg016,
       END OF ty_cosp.

DATA: gt_cosp TYPE TABLE OF ty_cosp,
      gs_cosp TYPE ty_cosp.

TYPES: BEGIN OF ty_alv,
         bukrs  TYPE bukrs,
         kokrs  TYPE kokrs,
         kostl  TYPE kostl,
         ktext  TYPE ktext,
         kstar  TYPE kstar,
         kstxt  TYPE txt50_skat,
         wrttp  TYPE co_wrttp,
         versn  TYPE versn,
         gjahr  TYPE gjahr,
         twaer  TYPE twaer,
         betrag TYPE cosp-wkg001,
       END OF ty_alv.

DATA: gt_alv TYPE TABLE OF ty_alv,
      gs_alv TYPE ty_alv.

DATA: gv_kokrs TYPE kokrs,
      gv_wrttp TYPE cosp-wrttp,
      gv_ktopl TYPE ktopl.

DATA: gt_fcat   TYPE lvc_t_fcat,
      gs_fcat   TYPE lvc_s_fcat,
      gs_layout TYPE lvc_s_layo.
