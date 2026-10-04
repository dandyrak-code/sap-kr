*&---------------------------------------------------------------------*
*& Include ZRFX0010_TOP                             - Report ZRFX0010
*&---------------------------------------------------------------------*
REPORT zrfx0010.

TABLES: acdoca, bsak, bsad, bseg.

CONSTANTS: c_rldnr TYPE acdoca-rldnr VALUE '0L'.   " 선도원장(Leading Ledger)

TYPES: BEGIN OF ty_fx,
         bukrs TYPE acdoca-rbukrs,
         belnr TYPE acdoca-belnr,
         gjahr TYPE acdoca-gjahr,
         docln TYPE acdoca-docln,
         racct TYPE acdoca-racct,
         hsl   TYPE acdoca-hsl,
         wsl   TYPE acdoca-wsl,
         rhcur TYPE acdoca-rhcur,
         rwcur TYPE acdoca-rwcur,
         poper TYPE acdoca-poper,
       END OF ty_fx.

DATA: gt_fx TYPE TABLE OF ty_fx,
      gs_fx TYPE ty_fx.

TYPES: BEGIN OF ty_docline,
         bukrs TYPE acdoca-rbukrs,
         belnr TYPE acdoca-belnr,
         gjahr TYPE acdoca-gjahr,
         docln TYPE acdoca-docln,
         koart TYPE acdoca-koart,
         racct TYPE acdoca-racct,
         lifnr TYPE acdoca-lifnr,
         kunnr TYPE acdoca-kunnr,
         hsl   TYPE acdoca-hsl,
         wsl   TYPE acdoca-wsl,
       END OF ty_docline.

DATA: gt_docline TYPE TABLE OF ty_docline,
      gs_docline TYPE ty_docline.

TYPES: BEGIN OF ty_cleared,
         fx_bukrs TYPE acdoca-rbukrs,
         fx_belnr TYPE acdoca-belnr,
         fx_gjahr TYPE acdoca-gjahr,
         payrate   TYPE decfloat34,
         koart     TYPE acdoca-koart,
         partner   TYPE lifnr,
         bukrs     TYPE bsak-bukrs,
         belnr     TYPE bsak-belnr,
         gjahr     TYPE bsak-gjahr,
         buzei     TYPE bsak-buzei,
         waers     TYPE bsak-waers,
         wrbtr     TYPE bsak-wrbtr,
         dmbtr     TYPE bsak-dmbtr,
         shkzg     TYPE bsak-shkzg,
         ebeln     TYPE bsak-ebeln,
         blart     TYPE bsak-blart,
         rebzg     TYPE bsak-rebzg,
         rebzj     TYPE bsak-rebzj,
         rebzz     TYPE bsak-rebzz,
         rebzt     TYPE bsak-rebzt,
         src_belnr TYPE bsak-belnr,
         src_gjahr TYPE bsak-gjahr,
       END OF ty_cleared.

DATA: gt_cleared TYPE TABLE OF ty_cleared,
      gs_cleared TYPE ty_cleared.

TYPES: BEGIN OF ty_attr,
         bukrs      TYPE acdoca-rbukrs,
         belnr      TYPE acdoca-belnr,
         gjahr      TYPE acdoca-gjahr,
         docln      TYPE acdoca-docln,
         racct      TYPE acdoca-racct,
         paobjnr    TYPE acdoca-paobjnr,
         wsl        TYPE acdoca-wsl,
         hsl        TYPE acdoca-hsl,
         ebeln      TYPE acdoca-ebeln,
         ebelp      TYPE acdoca-ebelp,
         prctr      TYPE acdoca-prctr,
         rcntr      TYPE acdoca-rcntr,
         aufnr      TYPE acdoca-aufnr,
         ps_psp_pnr TYPE acdoca-ps_psp_pnr,
       END OF ty_attr.

DATA: gt_attr TYPE TABLE OF ty_attr,
      gs_attr TYPE ty_attr.

TYPES: BEGIN OF ty_paseg,
         paobjnr    TYPE acdoca-paobjnr,
         prctr      TYPE prctr,
         kndnr      TYPE kunde_pa,
         copa_kostl TYPE copa_kostl,
       END OF ty_paseg.

TYPES: BEGIN OF ty_pacust,
         kunnr TYPE kna1-kunnr,
         name1 TYPE kna1-name1,
       END OF ty_pacust.

DATA: gt_pacust TYPE TABLE OF ty_pacust.

TYPES: BEGIN OF ty_pctxt,
         prctr TYPE prctr,
         ktext TYPE cepct-ktext,
       END OF ty_pctxt.

TYPES: BEGIN OF ty_acctxt,
         saknr TYPE skat-saknr,
         txt50 TYPE skat-txt50,
       END OF ty_acctxt.

DATA: gt_paseg  TYPE TABLE OF ty_paseg,
      gt_pctxt  TYPE TABLE OF ty_pctxt,
      gt_acctxt TYPE TABLE OF ty_acctxt.

TYPES: BEGIN OF ty_alv,
         fx_bukrs     TYPE acdoca-rbukrs,
         fx_belnr     TYPE acdoca-belnr,
         fx_gjahr     TYPE acdoca-gjahr,
         fx_konto     TYPE acdoca-racct,
         fx_poper     TYPE acdoca-poper,
         fx_amount    TYPE acdoca-hsl,
         fx_hwaer     TYPE acdoca-rhcur,
         koart        TYPE acdoca-koart,
         partner      TYPE lifnr,
         partner_nm   TYPE char40,
         inv_belnr    TYPE bsak-belnr,
         inv_gjahr    TYPE bsak-gjahr,
         item_type    TYPE char10,
         src_belnr    TYPE bsak-belnr,
         src_gjahr    TYPE bsak-gjahr,
         inv_docln    TYPE acdoca-docln,
         inv_racct    TYPE acdoca-racct,
         inv_racct_tx TYPE skat-txt50,
         paobjnr      TYPE acdoca-paobjnr,
         pa_prctr     TYPE prctr,
         pa_prctr_tx  TYPE cepct-ktext,
         pa_kndnr     TYPE kunde_pa,
         pa_kndnr_nm  TYPE kna1-name1,
         pa_kostl     TYPE copa_kostl,
         inv_waers    TYPE bsak-waers,
         inv_wrbtr    TYPE bsak-wrbtr,
         inv_dmbtr    TYPE bsak-dmbtr,
         line_wsl     TYPE acdoca-wsl,
         line_hsl     TYPE acdoca-hsl,
         item_diff    TYPE bsak-dmbtr,
         alloc_amt    TYPE bsak-dmbtr,
         chk_diff     TYPE bsak-dmbtr,
         ebeln        TYPE acdoca-ebeln,
         ebelp        TYPE acdoca-ebelp,
         prctr        TYPE acdoca-prctr,
         rcntr        TYPE acdoca-rcntr,
         aufnr        TYPE acdoca-aufnr,
         ps_psp_pnr   TYPE acdoca-ps_psp_pnr,
       END OF ty_alv.

DATA: gt_alv TYPE TABLE OF ty_alv,
      gs_alv TYPE ty_alv.
