*&---------------------------------------------------------------------*
*& Include          ZRFX0010_F01
*&---------------------------------------------------------------------*
*&---------------------------------------------------------------------*
*& Form F_INIT
*&---------------------------------------------------------------------*
FORM f_init.
  s_poper-sign   = 'I'.
  s_poper-option = 'BT'.
  s_poper-low    = '001'.
  s_poper-high   = |0{ sy-datum+4(2) }|.
  APPEND s_poper.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_SELECT_FX  (1단계: 회사코드/계정/기간에 해당하는 외환차손익 라인)
*&---------------------------------------------------------------------*
FORM f_select_fx.
  SELECT rbukrs AS bukrs, belnr, gjahr, docln, racct, hsl, wsl, rhcur, rwcur, poper
    FROM acdoca
    INTO TABLE @gt_fx
    WHERE rldnr  = @c_rldnr
      AND rbukrs = @p_bukrs
      AND racct IN @s_hkont
      AND gjahr  = @p_gjahr
      AND poper IN @s_poper.

  IF sy-subrc <> 0.
    MESSAGE '조회 조건에 해당하는 외환차손익 전표가 없습니다' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  " 한 전표에 환차 라인이 여러 개(송장별 차익/차손)면 전표 단위로 합산 → 배분은 전표당 한 번
  DATA lt_fx_doc TYPE TABLE OF ty_fx.
  LOOP AT gt_fx INTO gs_fx.
    READ TABLE lt_fx_doc ASSIGNING FIELD-SYMBOL(<fs_doc>)
      WITH KEY bukrs = gs_fx-bukrs
               belnr = gs_fx-belnr
               gjahr = gs_fx-gjahr.
    IF sy-subrc = 0.
      <fs_doc>-hsl = <fs_doc>-hsl + gs_fx-hsl.
    ELSE.
      APPEND gs_fx TO lt_fx_doc.
    ENDIF.
  ENDLOOP.
  gt_fx = lt_fx_doc.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_SELECT_DOCLINES  (외환차손익 전표와 같은 전표번호의 전체 라인)
*&---------------------------------------------------------------------*
FORM f_select_doclines.
  SELECT rbukrs AS bukrs, belnr, gjahr, docln, koart, racct, lifnr, kunnr, hsl, wsl
    FROM acdoca
    INTO TABLE @gt_docline
    FOR ALL ENTRIES IN @gt_fx
    WHERE rldnr  = @c_rldnr
      AND rbukrs = @gt_fx-bukrs
      AND belnr  = @gt_fx-belnr
      AND gjahr  = @gt_fx-gjahr.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_SELECT_CLEARED  (2~3단계: 매입채무/매출채권 라인 → BSAK/BSAD 청산송장)
*&---------------------------------------------------------------------*
FORM f_select_cleared.
  TYPES: BEGIN OF ty_recon,
           fx_bukrs TYPE acdoca-rbukrs,
           fx_belnr TYPE acdoca-belnr,
           fx_gjahr TYPE acdoca-gjahr,
           payrate  TYPE decfloat34,
           koart    TYPE acdoca-koart,
           partner  TYPE lifnr,
         END OF ty_recon.

  " SELECT 필드 목록과 1:1로 맞춘 로컬 타입(BSAK/BSAD 전체 구조체를 쓰면 위치 매핑이 어긋남)
  TYPES: BEGIN OF ty_bsak_sel,
           bukrs TYPE bsak-bukrs,
           lifnr TYPE bsak-lifnr,
           gjahr TYPE bsak-gjahr,
           belnr TYPE bsak-belnr,
           buzei TYPE bsak-buzei,
           waers TYPE bsak-waers,
           augbl TYPE bsak-augbl,
           auggj TYPE bsak-auggj,
           wrbtr TYPE bsak-wrbtr,
           dmbtr TYPE bsak-dmbtr,
           shkzg TYPE bsak-shkzg,
           ebeln TYPE bsak-ebeln,
           blart TYPE bsak-blart,
           rebzg TYPE bsak-rebzg,
           rebzj TYPE bsak-rebzj,
           rebzz TYPE bsak-rebzz,
           rebzt TYPE bsak-rebzt,
         END OF ty_bsak_sel.

  TYPES: BEGIN OF ty_bsad_sel,
           bukrs TYPE bsad-bukrs,
           kunnr TYPE bsad-kunnr,
           gjahr TYPE bsad-gjahr,
           belnr TYPE bsad-belnr,
           buzei TYPE bsad-buzei,
           waers TYPE bsad-waers,
           augbl TYPE bsad-augbl,
           auggj TYPE bsad-auggj,
           wrbtr TYPE bsad-wrbtr,
           dmbtr TYPE bsad-dmbtr,
           shkzg TYPE bsad-shkzg,
           blart TYPE bsad-blart,
           rebzg TYPE bsad-rebzg,
           rebzj TYPE bsad-rebzj,
           rebzz TYPE bsad-rebzz,
           rebzt TYPE bsad-rebzt,
         END OF ty_bsad_sel.

  DATA: lt_recon    TYPE TABLE OF ty_recon,
        ls_recon    TYPE ty_recon,
        lt_recon_k  TYPE TABLE OF ty_recon,
        lt_recon_d  TYPE TABLE OF ty_recon,
        lt_bsak     TYPE TABLE OF ty_bsak_sel,
        ls_bsak     TYPE ty_bsak_sel,
        lt_bsad     TYPE TABLE OF ty_bsad_sel,
        ls_bsad     TYPE ty_bsad_sel,
        lv_hsl_sum  TYPE acdoca-hsl,
        lv_wsl_sum  TYPE acdoca-wsl.

  " 지급환율: 같은 전표에서 매입채무/매출채권을 제외하고 외화금액이 있는 라인(은행 등 결제측)의 HSL/WSL 합계비.
  " 환차 라인과 외화평가 조정 라인은 외화금액이 0이라 자동 제외된다.
  LOOP AT gt_fx INTO gs_fx.
    CLEAR: lv_hsl_sum, lv_wsl_sum.

    LOOP AT gt_docline INTO gs_docline
      WHERE bukrs = gs_fx-bukrs
        AND belnr = gs_fx-belnr
        AND gjahr = gs_fx-gjahr
        AND koart <> 'K'
        AND koart <> 'D'
        AND wsl   <> 0.
      lv_hsl_sum = lv_hsl_sum + gs_docline-hsl.
      lv_wsl_sum = lv_wsl_sum + gs_docline-wsl.
    ENDLOOP.

    CLEAR ls_recon.
    ls_recon-fx_bukrs = gs_fx-bukrs.
    ls_recon-fx_belnr = gs_fx-belnr.
    ls_recon-fx_gjahr = gs_fx-gjahr.
    IF lv_wsl_sum <> 0.
      ls_recon-payrate = abs( lv_hsl_sum ) / abs( lv_wsl_sum ).
    ELSE.
      " 결제측 외화 라인이 없는 반제(송장-대변메모 상계 등)는 전표 헤더환율 사용
      PERFORM f_get_header_rate USING gs_fx CHANGING ls_recon-payrate.
    ENDIF.

    LOOP AT gt_docline INTO gs_docline
      WHERE bukrs = gs_fx-bukrs
        AND belnr = gs_fx-belnr
        AND gjahr = gs_fx-gjahr
        AND koart = 'K'.
      ls_recon-koart   = 'K'.
      ls_recon-partner = gs_docline-lifnr.
      APPEND ls_recon TO lt_recon.
      APPEND ls_recon TO lt_recon_k.
    ENDLOOP.

    LOOP AT gt_docline INTO gs_docline
      WHERE bukrs = gs_fx-bukrs
        AND belnr = gs_fx-belnr
        AND gjahr = gs_fx-gjahr
        AND koart = 'D'.
      ls_recon-koart   = 'D'.
      ls_recon-partner = gs_docline-kunnr.
      APPEND ls_recon TO lt_recon.
      APPEND ls_recon TO lt_recon_d.
    ENDLOOP.
  ENDLOOP.

  IF lt_recon IS INITIAL.
    MESSAGE '외환차손익 전표에서 매입채무/매출채권 라인을 찾지 못했습니다' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  " 3단계: 이 전표(AUGBL)가 정리한 매입채무/매출채권 원천 송장
  IF lt_recon_k IS NOT INITIAL.
    SELECT bukrs, lifnr, gjahr, belnr, buzei, waers, augbl, auggj, wrbtr, dmbtr, shkzg,
           ebeln, blart, rebzg, rebzj, rebzz, rebzt
      FROM bsak
      INTO TABLE @lt_bsak
      FOR ALL ENTRIES IN @lt_recon_k
      WHERE bukrs = @lt_recon_k-fx_bukrs
        AND lifnr = @lt_recon_k-partner
        AND augbl = @lt_recon_k-fx_belnr
        AND auggj = @lt_recon_k-fx_gjahr
        AND belnr <> @lt_recon_k-fx_belnr.
  ENDIF.

  IF lt_recon_d IS NOT INITIAL.
    SELECT bukrs, kunnr, gjahr, belnr, buzei, waers, augbl, auggj, wrbtr, dmbtr, shkzg,
           blart, rebzg, rebzj, rebzz, rebzt
      FROM bsad
      INTO TABLE @lt_bsad
      FOR ALL ENTRIES IN @lt_recon_d
      WHERE bukrs = @lt_recon_d-fx_bukrs
        AND kunnr = @lt_recon_d-partner
        AND augbl = @lt_recon_d-fx_belnr
        AND auggj = @lt_recon_d-fx_gjahr
        AND belnr <> @lt_recon_d-fx_belnr.
  ENDIF.

  LOOP AT lt_bsak INTO ls_bsak.
    READ TABLE lt_recon_k INTO ls_recon
      WITH KEY fx_bukrs = ls_bsak-bukrs
               partner  = ls_bsak-lifnr
               fx_belnr = ls_bsak-augbl
               fx_gjahr = ls_bsak-auggj.
    CHECK sy-subrc = 0.

    APPEND VALUE ty_cleared(
      fx_bukrs = ls_recon-fx_bukrs
      fx_belnr = ls_recon-fx_belnr
      fx_gjahr = ls_recon-fx_gjahr
      payrate  = ls_recon-payrate
      koart    = 'K'
      partner  = ls_bsak-lifnr
      bukrs    = ls_bsak-bukrs
      belnr    = ls_bsak-belnr
      gjahr    = ls_bsak-gjahr
      buzei    = ls_bsak-buzei
      waers    = ls_bsak-waers
      wrbtr    = ls_bsak-wrbtr
      dmbtr    = ls_bsak-dmbtr
      shkzg    = ls_bsak-shkzg
      ebeln    = ls_bsak-ebeln
      blart    = ls_bsak-blart
      rebzg    = ls_bsak-rebzg
      rebzj    = ls_bsak-rebzj
      rebzz    = ls_bsak-rebzz
      rebzt    = ls_bsak-rebzt
    ) TO gt_cleared.
  ENDLOOP.

  LOOP AT lt_bsad INTO ls_bsad.
    READ TABLE lt_recon_d INTO ls_recon
      WITH KEY fx_bukrs = ls_bsad-bukrs
               partner  = ls_bsad-kunnr
               fx_belnr = ls_bsad-augbl
               fx_gjahr = ls_bsad-auggj.
    CHECK sy-subrc = 0.

    APPEND VALUE ty_cleared(
      fx_bukrs = ls_recon-fx_bukrs
      fx_belnr = ls_recon-fx_belnr
      fx_gjahr = ls_recon-fx_gjahr
      payrate  = ls_recon-payrate
      koart    = 'D'
      partner  = ls_bsad-kunnr
      bukrs    = ls_bsad-bukrs
      belnr    = ls_bsad-belnr
      gjahr    = ls_bsad-gjahr
      buzei    = ls_bsad-buzei
      waers    = ls_bsad-waers
      wrbtr    = ls_bsad-wrbtr
      dmbtr    = ls_bsad-dmbtr
      shkzg    = ls_bsad-shkzg
      blart    = ls_bsad-blart
      rebzg    = ls_bsad-rebzg
      rebzj    = ls_bsad-rebzj
      rebzz    = ls_bsad-rebzz
      rebzt    = ls_bsad-rebzt
    ) TO gt_cleared.
  ENDLOOP.

  IF gt_cleared IS INITIAL.
    MESSAGE '청산된 원천 송장을 찾지 못했습니다' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  PERFORM f_resolve_source.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_GET_HEADER_RATE  (전표 헤더환율 → 내부금액 기준 환율)
*&---------------------------------------------------------------------*
FORM f_get_header_rate USING    ps_fx   TYPE ty_fx
                       CHANGING pv_rate TYPE decfloat34.
  DATA: lv_fc TYPE acdoca-wsl VALUE '10000.00',
        lv_lc TYPE acdoca-hsl.

  CLEAR pv_rate.
  CHECK ps_fx-rwcur <> ps_fx-rhcur.

  SELECT SINGLE kursf, budat
    FROM bkpf
    WHERE bukrs = @ps_fx-bukrs
      AND belnr = @ps_fx-belnr
      AND gjahr = @ps_fx-gjahr
    INTO @DATA(ls_bkpf).
  CHECK sy-subrc = 0 AND ls_bkpf-kursf IS NOT INITIAL.

  " 금액은 내부값(KRW 0.01 = 1원)이라 통화 소수자리를 처리하는 표준 함수로 환산해서 비율을 구한다
  CALL FUNCTION 'CONVERT_TO_LOCAL_CURRENCY'
    EXPORTING
      date             = ls_bkpf-budat
      foreign_amount   = lv_fc
      foreign_currency = ps_fx-rwcur
      local_currency   = ps_fx-rhcur
      rate             = ls_bkpf-kursf
      read_tcurr       = space
    IMPORTING
      local_amount     = lv_lc
    EXCEPTIONS
      OTHERS           = 1.
  IF sy-subrc = 0.
    pv_rate = lv_lc / lv_fc.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_RESOLVE_SOURCE  (부분입금/잔여항목 → 참조 송장으로 역추적)
*&---------------------------------------------------------------------*
FORM f_resolve_source.
  DATA: lv_belnr TYPE bseg-belnr,
        lv_gjahr TYPE bseg-gjahr,
        lv_buzei TYPE bseg-buzei.

  LOOP AT gt_cleared ASSIGNING FIELD-SYMBOL(<fs_clr>).
    <fs_clr>-src_belnr = <fs_clr>-belnr.
    <fs_clr>-src_gjahr = <fs_clr>-gjahr.

    " 후속전표유형: Z/O = 부분입금, V/Q = 잔여항목 (대변메모의 송장참조는 공란 → 자기 자신이 원천)
    CHECK <fs_clr>-rebzg IS NOT INITIAL
      AND ( <fs_clr>-rebzt = 'Z' OR <fs_clr>-rebzt = 'O'
         OR <fs_clr>-rebzt = 'V' OR <fs_clr>-rebzt = 'Q' ).

    lv_belnr = <fs_clr>-rebzg.
    lv_gjahr = COND #( WHEN <fs_clr>-rebzj IS INITIAL THEN <fs_clr>-gjahr ELSE <fs_clr>-rebzj ).
    lv_buzei = <fs_clr>-rebzz.

    " 잔여항목의 잔여항목처럼 참조가 이어지면 원 송장에 닿을 때까지 따라간다
    DO 10 TIMES.
      SELECT SINGLE rebzg, rebzj, rebzz, rebzt
        FROM bseg
        WHERE bukrs = @<fs_clr>-bukrs
          AND belnr = @lv_belnr
          AND gjahr = @lv_gjahr
          AND buzei = @lv_buzei
        INTO @DATA(ls_ref).
      IF sy-subrc <> 0
        OR ls_ref-rebzg IS INITIAL
        OR NOT ( ls_ref-rebzt = 'Z' OR ls_ref-rebzt = 'O'
              OR ls_ref-rebzt = 'V' OR ls_ref-rebzt = 'Q' ).
        EXIT.
      ENDIF.

      lv_buzei = ls_ref-rebzz.
      lv_belnr = ls_ref-rebzg.
      lv_gjahr = COND #( WHEN ls_ref-rebzj IS INITIAL THEN lv_gjahr ELSE ls_ref-rebzj ).
    ENDDO.

    <fs_clr>-src_belnr = lv_belnr.
    <fs_clr>-src_gjahr = lv_gjahr.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_SELECT_ATTR  (4단계: 원천 송장의 귀속 정보 - PO/코스트센터/오더/WBS)
*&---------------------------------------------------------------------*
FORM f_select_attr.
  SELECT rbukrs AS bukrs, belnr, gjahr, docln, racct, paobjnr, wsl, hsl,
         ebeln, ebelp, prctr, rcntr, aufnr, ps_psp_pnr
    FROM acdoca
    INTO TABLE @gt_attr
    FOR ALL ENTRIES IN @gt_cleared
    WHERE rldnr  = @c_rldnr
      AND rbukrs = @gt_cleared-bukrs
      AND belnr  = @gt_cleared-src_belnr
      AND gjahr  = @gt_cleared-src_gjahr
      AND koart NOT IN ( 'K', 'D' ).
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_SELECT_PASEG  (원천송장 상대계정명 + PA segment의 손익센터)
*&---------------------------------------------------------------------*
FORM f_select_paseg.
  DATA: lt_paobj   TYPE TABLE OF ty_attr,
        lv_ktopl   TYPE t001-ktopl,
        lv_kokrs   TYPE tka01-kokrs,
        lv_erkrs   TYPE tka01-erkrs,
        lv_tabname TYPE tabname.

  CHECK gt_attr IS NOT INITIAL.

  SELECT SINGLE ktopl FROM t001 WHERE bukrs = @p_bukrs INTO @lv_ktopl.

  SELECT saknr, txt50
    FROM skat
    INTO TABLE @gt_acctxt
    FOR ALL ENTRIES IN @gt_attr
    WHERE spras = @sy-langu
      AND ktopl = @lv_ktopl
      AND saknr = @gt_attr-racct.

  lt_paobj = gt_attr.
  DELETE lt_paobj WHERE paobjnr IS INITIAL.
  CHECK lt_paobj IS NOT INITIAL.
  SORT lt_paobj BY paobjnr.
  DELETE ADJACENT DUPLICATES FROM lt_paobj COMPARING paobjnr.

  SELECT SINGLE b~kokrs, b~erkrs
    FROM tka02 AS a
    INNER JOIN tka01 AS b ON b~kokrs = a~kokrs
    WHERE a~bukrs = @p_bukrs
    INTO (@lv_kokrs, @lv_erkrs).
  CHECK lv_erkrs IS NOT INITIAL.

  " 계정기반 CO-PA: ACDOCA-PAOBJNR은 운영범위별 테이블 CE4<운영범위>_ACCT의 키
  lv_tabname = |CE4{ lv_erkrs }_ACCT|.

  TRY.
      SELECT paobjnr, prctr, kndnr, copa_kostl
        FROM (lv_tabname)
        INTO TABLE @gt_paseg
        FOR ALL ENTRIES IN @lt_paobj
        WHERE aktbo   = 'X'
          AND paobjnr = @lt_paobj-paobjnr.
    CATCH cx_sy_dynamic_osql_error.
      MESSAGE |PA segment 테이블 { lv_tabname } 조회에 실패했습니다| TYPE 'S' DISPLAY LIKE 'W'.
      RETURN.
  ENDTRY.

  CHECK gt_paseg IS NOT INITIAL.

  SELECT prctr, ktext
    FROM cepct
    INTO TABLE @gt_pctxt
    FOR ALL ENTRIES IN @gt_paseg
    WHERE spras  = @sy-langu
      AND kokrs  = @lv_kokrs
      AND prctr  = @gt_paseg-prctr
      AND datbi >= @sy-datum.

  DATA(lt_pakn) = gt_paseg.
  DELETE lt_pakn WHERE kndnr IS INITIAL.
  CHECK lt_pakn IS NOT INITIAL.

  SELECT kunnr, name1
    FROM kna1
    INTO TABLE @gt_pacust
    FOR ALL ENTRIES IN @lt_pakn
    WHERE kunnr = @lt_pakn-kndnr.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_BUILD_ALV
*&---------------------------------------------------------------------*
FORM f_build_alv.
  TYPES: BEGIN OF ty_chk,
           bukrs TYPE acdoca-rbukrs,
           belnr TYPE acdoca-belnr,
           gjahr TYPE acdoca-gjahr,
           diff  TYPE decfloat34,
         END OF ty_chk.

  DATA: lv_inv_diff TYPE decfloat34,
        lv_sum_wsl  TYPE decfloat34,
        lv_sum_hsl  TYPE decfloat34,
        lv_share    TYPE decfloat34,
        lv_lines    TYPE i,
        lv_sign     TYPE i,
        lt_chk      TYPE TABLE OF ty_chk.

  LOOP AT gt_cleared INTO gs_cleared.
    READ TABLE gt_fx INTO gs_fx
      WITH KEY bukrs = gs_cleared-fx_bukrs
               belnr = gs_cleared-fx_belnr
               gjahr = gs_cleared-fx_gjahr.
    CHECK sy-subrc = 0.

    " BSAK/BSAD 금액은 항상 양수 → 차변(S) +, 대변(H) − 로 부호를 붙여야 송장과 부분입금 라인이 상쇄된다
    lv_sign = COND #( WHEN gs_cleared-shkzg = 'H' THEN -1 ELSE 1 ).

    DATA(ls_base) = VALUE ty_alv(
      fx_bukrs  = gs_cleared-fx_bukrs
      fx_belnr  = gs_cleared-fx_belnr
      fx_gjahr  = gs_cleared-fx_gjahr
      fx_konto  = gs_fx-racct
      fx_poper  = gs_fx-poper
      fx_amount = gs_fx-hsl
      fx_hwaer  = gs_fx-rhcur
      koart     = gs_cleared-koart
      partner   = gs_cleared-partner
      inv_belnr = gs_cleared-belnr
      inv_gjahr = gs_cleared-gjahr
      inv_waers = gs_cleared-waers
      inv_wrbtr = gs_cleared-wrbtr * lv_sign
      inv_dmbtr = gs_cleared-dmbtr * lv_sign
      item_type = COND #( WHEN gs_cleared-src_belnr <> gs_cleared-belnr
                             AND ( gs_cleared-rebzt = 'Z' OR gs_cleared-rebzt = 'O' ) THEN '부분입금'
                          WHEN gs_cleared-src_belnr <> gs_cleared-belnr THEN '잔여항목'
                          WHEN ( gs_cleared-koart = 'D' AND gs_cleared-shkzg = 'S' )
                            OR ( gs_cleared-koart = 'K' AND gs_cleared-shkzg = 'H' ) THEN '송장'
                          ELSE '대변메모' )
      src_belnr = gs_cleared-src_belnr
      src_gjahr = gs_cleared-src_gjahr
      ebeln     = gs_cleared-ebeln ).

    IF gs_cleared-koart = 'K'.
      SELECT SINGLE name1 FROM lfa1 INTO @ls_base-partner_nm WHERE lifnr = @gs_cleared-partner.
    ELSE.
      SELECT SINGLE name1 FROM kna1 INTO @ls_base-partner_nm WHERE kunnr = @gs_cleared-partner.
    ENDIF.

    lv_inv_diff = lv_sign * ( gs_cleared-dmbtr - gs_cleared-wrbtr * gs_cleared-payrate ).

    READ TABLE lt_chk ASSIGNING FIELD-SYMBOL(<fs_chk>)
      WITH KEY bukrs = gs_cleared-fx_bukrs
               belnr = gs_cleared-fx_belnr
               gjahr = gs_cleared-fx_gjahr.
    IF sy-subrc <> 0.
      APPEND VALUE #( bukrs = gs_cleared-fx_bukrs
                      belnr = gs_cleared-fx_belnr
                      gjahr = gs_cleared-fx_gjahr ) TO lt_chk ASSIGNING <fs_chk>.
    ENDIF.
    <fs_chk>-diff = <fs_chk>-diff + lv_inv_diff.

    " 부분입금/잔여항목은 역추적한 원 송장(src)의 라인으로 배분
    CLEAR: lv_sum_wsl, lv_sum_hsl, lv_lines.
    LOOP AT gt_attr INTO gs_attr
      WHERE bukrs = gs_cleared-bukrs
        AND belnr = gs_cleared-src_belnr
        AND gjahr = gs_cleared-src_gjahr.
      lv_sum_wsl = lv_sum_wsl + gs_attr-wsl.
      lv_sum_hsl = lv_sum_hsl + gs_attr-hsl.
      lv_lines   = lv_lines + 1.
    ENDLOOP.

    IF lv_lines = 0.
      ls_base-item_diff = lv_inv_diff.
      APPEND ls_base TO gt_alv.
      CONTINUE.
    ENDIF.

    " 송장 단위 환차를 상대계정 라인의 외화금액(부호 포함) 비중으로 나눈다 → 라인 합계 = 송장 환차
    LOOP AT gt_attr INTO gs_attr
      WHERE bukrs = gs_cleared-bukrs
        AND belnr = gs_cleared-src_belnr
        AND gjahr = gs_cleared-src_gjahr.
      DATA(ls_alv) = ls_base.

      IF lv_sum_wsl <> 0.
        lv_share = gs_attr-wsl / lv_sum_wsl.
      ELSEIF lv_sum_hsl <> 0.
        lv_share = gs_attr-hsl / lv_sum_hsl.
      ELSE.
        lv_share = 1 / CONV decfloat34( lv_lines ).
      ENDIF.

      ls_alv-inv_docln  = gs_attr-docln.
      ls_alv-inv_racct  = gs_attr-racct.
      ls_alv-paobjnr    = gs_attr-paobjnr.
      ls_alv-line_wsl   = gs_attr-wsl.
      ls_alv-line_hsl   = gs_attr-hsl.
      ls_alv-item_diff  = lv_inv_diff * lv_share.
      ls_alv-ebelp      = gs_attr-ebelp.
      ls_alv-prctr      = gs_attr-prctr.
      ls_alv-rcntr      = gs_attr-rcntr.
      ls_alv-aufnr      = gs_attr-aufnr.
      ls_alv-ps_psp_pnr = gs_attr-ps_psp_pnr.
      IF ls_alv-ebeln IS INITIAL.
        ls_alv-ebeln = gs_attr-ebeln.
      ENDIF.

      READ TABLE gt_acctxt INTO DATA(ls_acctxt) WITH KEY saknr = gs_attr-racct.
      IF sy-subrc = 0.
        ls_alv-inv_racct_tx = ls_acctxt-txt50.
      ENDIF.

      READ TABLE gt_paseg INTO DATA(ls_paseg) WITH KEY paobjnr = gs_attr-paobjnr.
      IF sy-subrc = 0.
        ls_alv-pa_prctr = ls_paseg-prctr.
        ls_alv-pa_kndnr = ls_paseg-kndnr.
        ls_alv-pa_kostl = ls_paseg-copa_kostl.
        READ TABLE gt_pacust INTO DATA(ls_pacust) WITH KEY kunnr = ls_paseg-kndnr.
        IF sy-subrc = 0.
          ls_alv-pa_kndnr_nm = ls_pacust-name1.
        ENDIF.
        READ TABLE gt_pctxt INTO DATA(ls_pctxt) WITH KEY prctr = ls_paseg-prctr.
        IF sy-subrc = 0.
          ls_alv-pa_prctr_tx = ls_pctxt-ktext.
        ENDIF.
      ENDIF.

      APPEND ls_alv TO gt_alv.
    ENDLOOP.
  ENDLOOP.

  " 검증차이 = 외환차 전표금액 − 항목별 환차 합계. 0이 아니면 외화평가 잔액·수수료 등이 섞인 전표
  LOOP AT gt_alv ASSIGNING FIELD-SYMBOL(<fs_row>).
    READ TABLE lt_chk ASSIGNING <fs_chk>
      WITH KEY bukrs = <fs_row>-fx_bukrs
               belnr = <fs_row>-fx_belnr
               gjahr = <fs_row>-fx_gjahr.
    IF sy-subrc = 0.
      <fs_row>-chk_diff = <fs_row>-fx_amount - <fs_chk>-diff.
    ENDIF.
  ENDLOOP.

  PERFORM f_calc_allocation.

  IF gt_alv IS INITIAL.
    MESSAGE '표시할 데이터가 없습니다' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_CALC_ALLOCATION  (전체 환차금액을 항목별 환차 비율로 배분 + 끝전조정)
*&---------------------------------------------------------------------*
FORM f_calc_allocation.
  DATA: lv_diff_sum  TYPE bsak-dmbtr,
        lv_alloc_sum TYPE bsak-dmbtr,
        lv_last_idx  TYPE i.

  LOOP AT gt_fx INTO gs_fx.
    CLEAR: lv_diff_sum, lv_alloc_sum, lv_last_idx.

    LOOP AT gt_alv ASSIGNING FIELD-SYMBOL(<fs_alv>)
      WHERE fx_bukrs = gs_fx-bukrs
        AND fx_belnr = gs_fx-belnr
        AND fx_gjahr = gs_fx-gjahr.
      lv_diff_sum = lv_diff_sum + <fs_alv>-item_diff.
      lv_last_idx = sy-tabix.
    ENDLOOP.

    CHECK lv_diff_sum <> 0.

    LOOP AT gt_alv ASSIGNING FIELD-SYMBOL(<fs_alv2>)
      WHERE fx_bukrs = gs_fx-bukrs
        AND fx_belnr = gs_fx-belnr
        AND fx_gjahr = gs_fx-gjahr.
      IF sy-tabix = lv_last_idx.
        <fs_alv2>-alloc_amt = gs_fx-hsl - lv_alloc_sum.
      ELSE.
        " 금액필드는 소수 2자리 내부값(KRW는 0.01 = 1원)이므로 최소단위인 dec = 2로 반올림
        <fs_alv2>-alloc_amt = round( val = gs_fx-hsl * <fs_alv2>-item_diff / lv_diff_sum dec = 2 ).
        lv_alloc_sum = lv_alloc_sum + <fs_alv2>-alloc_amt.
      ENDIF.
    ENDLOOP.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_DISPLAY_ALV
*&---------------------------------------------------------------------*
FORM f_display_alv.
  DATA: lt_fcat   TYPE lvc_t_fcat,
        ls_layout TYPE lvc_s_layo.

  ls_layout-zebra      = abap_true.
  ls_layout-cwidth_opt = abap_true.

  lt_fcat = VALUE #(
    ( fieldname = 'FX_BUKRS'   coltext = '회사코드'         outputlen = 6  )
    ( fieldname = 'FX_BELNR'   coltext = '외환차전표'       outputlen = 10 )
    ( fieldname = 'FX_GJAHR'   coltext = '연도'             outputlen = 5  )
    ( fieldname = 'FX_KONTO'   coltext = 'FI계정'           outputlen = 10 )
    ( fieldname = 'FX_POPER'   coltext = '기간'             outputlen = 4  )
    ( fieldname = 'FX_AMOUNT'    coltext = '외환차손익금액' outputlen = 16 cfieldname = 'FX_HWAER' )
    ( fieldname = 'FX_HWAER'     coltext = '원화통화'       outputlen = 5  )
    ( fieldname = 'KOART'        coltext = '구분'           outputlen = 4  )
    ( fieldname = 'PARTNER'      coltext = '거래처'         outputlen = 10 )
    ( fieldname = 'PARTNER_NM'   coltext = '거래처명'       outputlen = 20 )
    ( fieldname = 'INV_BELNR'    coltext = '반제항목'       outputlen = 10 )
    ( fieldname = 'INV_GJAHR'    coltext = '반제항목연도'   outputlen = 5  )
    ( fieldname = 'ITEM_TYPE'    coltext = '항목유형'       outputlen = 8  )
    ( fieldname = 'SRC_BELNR'    coltext = '원천송장'       outputlen = 10 )
    ( fieldname = 'SRC_GJAHR'    coltext = '원천송장연도'   outputlen = 5  )
    ( fieldname = 'INV_DOCLN'    coltext = '송장라인'       outputlen = 6  )
    ( fieldname = 'INV_RACCT'    coltext = '상대계정'       outputlen = 10 )
    ( fieldname = 'INV_RACCT_TX' coltext = '상대계정명'     outputlen = 20 )
    ( fieldname = 'PAOBJNR'      coltext = 'PA세그먼트'     outputlen = 10 )
    ( fieldname = 'PA_PRCTR'     coltext = 'PA손익센터'     outputlen = 10 )
    ( fieldname = 'PA_PRCTR_TX'  coltext = 'PA손익센터명'   outputlen = 20 )
    ( fieldname = 'PA_KNDNR'     coltext = 'PA고객'         outputlen = 10 )
    ( fieldname = 'PA_KNDNR_NM'  coltext = 'PA고객명'       outputlen = 20 )
    ( fieldname = 'PA_KOSTL'     coltext = 'PA코스트센터'   outputlen = 10 )
    ( fieldname = 'INV_WAERS'    coltext = '송장통화'       outputlen = 5  )
    ( fieldname = 'INV_WRBTR'    coltext = '반제항목외화'   outputlen = 16 cfieldname = 'INV_WAERS' )
    ( fieldname = 'INV_DMBTR'    coltext = '반제항목원화'   outputlen = 16 cfieldname = 'FX_HWAER' )
    ( fieldname = 'LINE_WSL'     coltext = '라인외화금액'   outputlen = 16 cfieldname = 'INV_WAERS' )
    ( fieldname = 'LINE_HSL'     coltext = '라인원화금액'   outputlen = 16 cfieldname = 'FX_HWAER' )
    ( fieldname = 'ITEM_DIFF'    coltext = '라인별환차'     outputlen = 16 cfieldname = 'FX_HWAER' )
    ( fieldname = 'ALLOC_AMT'    coltext = '배분환차금액'   outputlen = 16 cfieldname = 'FX_HWAER' do_sum = abap_true )
    ( fieldname = 'CHK_DIFF'     coltext = '검증차이'       outputlen = 16 cfieldname = 'FX_HWAER' )
    ( fieldname = 'EBELN'      coltext = '구매오더'         outputlen = 10 )
    ( fieldname = 'EBELP'      coltext = '오더품목'         outputlen = 5  )
    ( fieldname = 'PRCTR'      coltext = '손익센터'         outputlen = 10 )
    ( fieldname = 'RCNTR'      coltext = '코스트센터'       outputlen = 10 )
    ( fieldname = 'AUFNR'      coltext = '오더'             outputlen = 12 )
    ( fieldname = 'PS_PSP_PNR' coltext = 'WBS내부번호'      outputlen = 8  ) ).

  CALL FUNCTION 'REUSE_ALV_GRID_DISPLAY_LVC'
    EXPORTING
      i_callback_program = sy-repid
      is_layout_lvc       = ls_layout
      it_fieldcat_lvc      = lt_fcat
    TABLES
      t_outtab             = gt_alv
    EXCEPTIONS
      program_error         = 1
      OTHERS                = 2.

  IF sy-subrc <> 0.
    MESSAGE ID sy-msgid TYPE sy-msgty NUMBER sy-msgno
            WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4.
  ENDIF.
ENDFORM.
