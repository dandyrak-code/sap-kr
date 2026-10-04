@AbapCatalog.sqlViewName: 'ZVIF18ALACCL1'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Accounts used in alloc. structures L1'
-- L1: classic DDIC-based CDS view for S/4HANA 1909 (ABAP 7.54). Same logic as ZVIF18_ALLOC_ACCT.
-- One row per G/L account an allocation structure uses, by role: source (range or group),
-- settlement cost element per receiver category, assessment cost element.
define view ZVIF18_ALLOC_ACCT_L1
  -- 1) source cost element range
  as select from ZVIF18_ALLOC_L1 as e
    inner join   tka01 on tka01.kokrs = e.kokrs
    inner join   ska1  on  ska1.ktopl = tka01.ktopl
                       and ska1.saknr >= e.kstar_min
                       and (    ska1.saknr <= e.kstar_max
                             or ( e.kstar_max = '' and ska1.saknr = e.kstar_min ) )
{
  key e.absch,
  key e.abzuo,
  key e.kokrs,
  key cast( 'Source' as abap.char(16) )     as acct_role,
  key cast( '' as abap.char(2) )            as rcv_cat,
  key cast( ska1.saknr as saknr )           as saknr,
      cast( 'RANGE' as abap.char(5) )       as src_type,
      cast( '' as abap.char(15) )           as setnr,
      e.absch_text,
      e.abzuo_text
}
where
      e.fname    = 'KSTAR'
  and e.src_type = 'RANGE'

union

  -- 2) source cost element group (stored as class 0102 even when TKB5E-CLASS says 0H)
  select from ZVIF18_ALLOC_L1 as e
    inner join   tka01 on tka01.kokrs = e.kokrs
    inner join   ZVIF18_SET_OBJ_L1 as s on  s.setclass = '0102'
                                     and s.obj_type = 'ACCT'
                                     and s.setname  = e.setnr
                                     and (    s.subclass = e.kokrs
                                           or s.subclass = tka01.ktopl )
{
  key e.absch,
  key e.abzuo,
  key e.kokrs,
  key cast( 'Source' as abap.char(16) )     as acct_role,
  key cast( '' as abap.char(2) )            as rcv_cat,
  key cast( s.obj_id as saknr )             as saknr,
      cast( 'SET' as abap.char(5) )         as src_type,
      cast( e.setnr as abap.char(15) )      as setnr,
      e.absch_text,
      e.abzuo_text
}
where
      e.fname    = 'KSTAR'
  and e.src_type = 'SET'

union

  -- 3) settlement cost element per receiver category
  select from ZVIF18_ALLOC_RCV_L1 as r
{
  key r.absch,
  key r.abzuo,
  key r.kokrs,
  key cast( 'SettlementCE' as abap.char(16) ) as acct_role,
  key cast( r.emtyp as abap.char(2) )       as rcv_cat,
  key cast( r.settle_ce as saknr )          as saknr,
      cast( 'TKB6' as abap.char(5) )        as src_type,
      cast( '' as abap.char(15) )           as setnr,
      r.absch_text,
      r.abzuo_text
}
where
  r.settle_ce <> ''

union

  -- 4) assessment cost element
  select from ZVIF18_ALLOC_L1 as e
{
  key e.absch,
  key e.abzuo,
  key e.kokrs,
  key cast( 'AssessmentCE' as abap.char(16) ) as acct_role,
  key cast( '' as abap.char(2) )            as rcv_cat,
  key cast( e.asacc as saknr )              as saknr,
      cast( 'ASACC' as abap.char(5) )       as src_type,
      cast( '' as abap.char(15) )           as setnr,
      e.absch_text,
      e.abzuo_text
}
where
  e.asacc <> ''
