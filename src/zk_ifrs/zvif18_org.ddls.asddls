@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Org: CoCd / CO Area / Op Concern / CoA'
define view entity ZVIF18_ORG
  as select from t001
    left outer to one join tka02 on  tka02.bukrs = t001.bukrs
                                 and tka02.gsber = ''
    left outer to one join tka01 on  tka01.kokrs = tka02.kokrs
{
  key t001.bukrs,
      t001.butxt,
      t001.land1,
      t001.waers,
      t001.ktopl,
      t001.periv,
      tka02.kokrs,
      tka01.bezei as kokrs_text,
      tka01.ktopl as kokrs_ktopl,
      tka01.erkrs
}
