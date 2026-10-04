@AbapCatalog.sqlViewName: 'ZVIF18ALLOCL1'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Allocation structure source L1'
-- L1: classic DDIC-based CDS view for S/4HANA 1909 (ABAP 7.54). Same logic as ZVIF18_ALLOC.
-- Allocation structure assignments with their source per controlling area (range or group)
-- and the assessment cost element. Settlement cost elements per receiver: ZVIF18_ALLOC_RCV_L1.
define view ZVIF18_ALLOC_L1
  as select from tkb5c as a
    inner join   tkb5e as e  on  e.absch = a.absch
                             and e.abzuo = a.abzuo
    left outer join tkb5al as al on  al.absch = e.absch
                                        and al.abzuo = e.abzuo
                                        and al.kokrs = e.kokrs
    left outer join tkb5b  as bt on  bt.spras = $session.system_language
                                        and bt.absch = a.absch
    left outer join tkb5d  as dt on  dt.spras = $session.system_language
                                        and dt.absch = a.absch
                                        and dt.abzuo = a.abzuo
{
  key a.absch,
  key a.abzuo,
  key e.kokrs,
  key e.fname,
      bt.stext   as absch_text,
      dt.ztext   as abzuo_text,
      e.class,
      e.setnr,
      e.kstar_min,
      e.kstar_max,
      cast( case when e.setnr     <> '' then 'SET'
                 when e.kstar_min <> '' then 'RANGE'
                 else '' end as abap.char(5) ) as src_type,
      al.asacc,
      al.kstarger
}
