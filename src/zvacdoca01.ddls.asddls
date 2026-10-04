@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'ACDOCA View'
define view entity ZVACDOCA01
  as select from acdoca
    left outer to one join skat on  skat.spras = $session.system_language
                                and skat.ktopl = acdoca.ktopl
                                and skat.saknr = acdoca.racct
    -- CSKT is time-dependent: join only the open-ended record so ACDOCA lines are never duplicated
    left outer to one join cskt on  cskt.spras = $session.system_language
                                and cskt.kokrs = acdoca.kokrs
                                and cskt.kostl = acdoca.rcntr
                                and cskt.datbi = '99991231'
{
  key acdoca.rldnr,
  key acdoca.rbukrs,
  key acdoca.gjahr,
  key acdoca.belnr,
  key acdoca.docln,
      acdoca.ryear,
      acdoca.rrcty,
      acdoca.vorgn,
      acdoca.vrgng,
      acdoca.bttype,
      acdoca.cbttype,
      acdoca.awtyp,
      acdoca.aworg,
      acdoca.awref,
      acdoca.awitem,
      acdoca.awitgrp,
      acdoca.subta,
      acdoca.rtcur,
      acdoca.rwcur,
      acdoca.rhcur,
      acdoca.rkcur,
      acdoca.rfccur,
      acdoca.runit,
      acdoca.rvunit,
      acdoca.rrunit,
      acdoca.rmsl_type,
      acdoca.riunit,
      acdoca.co_meinh,
      acdoca.racct,
      @EndUserText.label: 'G/L Account Short Text'
      skat.txt20 as racct_txt20,
      acdoca.rcntr,
      @EndUserText.label: 'Cost Center Name'
      cskt.ktext as rcntr_ktext,
      acdoca.prctr,
      acdoca.rfarea,
      acdoca.rbusa,
      acdoca.kokrs,
      acdoca.scntr,
      @Semantics.amount.currencyCode: 'rtcur'
      acdoca.tsl,
      @Semantics.amount.currencyCode: 'rwcur'
      acdoca.wsl,
      @Semantics.amount.currencyCode: 'rhcur'
      acdoca.hsl,
      @Semantics.amount.currencyCode: 'rkcur'
      acdoca.ksl,
      @Semantics.amount.currencyCode: 'rfccur'
      acdoca.fcsl,
      @Semantics.amount.currencyCode: 'rkcur'
      acdoca.kfsl,
      @Semantics.amount.currencyCode: 'rhcur'
      acdoca.hslext,
      @Semantics.quantity.unitOfMeasure: 'runit'
      acdoca.msl,
      @Semantics.quantity.unitOfMeasure: 'rvunit'
      acdoca.vmsl,
      @Semantics.quantity.unitOfMeasure: 'rrunit'
      acdoca.rmsl,
      @Semantics.quantity.unitOfMeasure: 'co_meinh'
      acdoca.co_megbtr,
      @Semantics.amount.currencyCode: 'rhcur'
      acdoca.hsalk3,
      @Semantics.amount.currencyCode: 'rhcur'
      acdoca.hpvprs,
      @Semantics.quantity.unitOfMeasure: 'riunit'
      acdoca.lbkum,
      acdoca.drcrk,
      acdoca.poper,
      acdoca.periv,
      acdoca.fiscyearper,
      acdoca.budat,
      acdoca.bldat,
      acdoca.blart,
      acdoca.buzei,
      acdoca.zuonr,
      acdoca.bschl,
      acdoca.bstat,
      acdoca.ktosl,
      acdoca.slalittype,
      acdoca.usnam,
      acdoca.timestamp,
      acdoca.rhoart,
      acdoca.glaccount_type,
      acdoca.ebeln,
      acdoca.ebelp,
      acdoca.matnr,
      acdoca.werks,
      acdoca.lifnr,
      acdoca.kunnr,
      acdoca.prctr_drvtn_source_type,
      acdoca.koart,
      acdoca.mwskz,
      acdoca.xopvw,
      acdoca.augbl,
      acdoca.auggj,
      acdoca.kalnr,
      acdoca.vprsv,
      acdoca.mlast,
      acdoca.bwkey,
      acdoca.hpeinh,
      acdoca.mlptyp,
      acdoca.mlcateg,
      acdoca.perart,
      acdoca.inv_mov_categ,
      acdoca.objnr,
      acdoca.hrkft,
      acdoca.parob1,
      acdoca.parobsrc,
      acdoca.uspob,
      acdoca.co_belkz,
      acdoca.co_beknz,
      acdoca.beltp,
      acdoca.muvflg,
      acdoca.gkont,
      acdoca.gkoar,
      acdoca.paobjnr,
      acdoca.xpaobjnr_co_rel,
      acdoca.scope,
      acdoca.pbukrs,
      acdoca.pscope,
      acdoca.bwstrat,
      acdoca.ukostl,
      acdoca.ulstar,
      acdoca.accas,
      acdoca.accasty,
      acdoca.lstar,
      acdoca.aufnr,
      acdoca.autyp,
      acdoca.ps_psp_pnr,
      acdoca.ps_posid,
      acdoca.ps_prj_pnr,
      acdoca.ps_pspid,
      acdoca.paccas,
      acdoca.paccasty,
      acdoca.plstar,
      acdoca.paufnr,
      acdoca.pautyp,
      acdoca.co_accasty_n1,
      acdoca.co_zlenr,
      acdoca.co_belnr,
      acdoca.co_buzei,
      acdoca.co_refbz,
      acdoca.arbid,
      acdoca.vornr
}
