@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Allocation cycle sender/receiver'
-- Segment selection criteria (senders, receivers, tracing factors) per field.
-- SETKIND texts are the fixed values of domain SETKIND.
define view entity ZVIF18_CYC_KEY
  as select from t811k as k
    inner join   ZVIF18_CYC_HDR as h on  h.tab   = k.tab
                                     and h.cycle = k.cycle
                                     and h.sdate = k.sdate
{
  key k.tab,
  key k.cycle,
  key k.sdate,
  key k.seqnr,
  key k.setkind,
  key k.pos,
      cast( case k.setkind when '0' then 'CycleSet'
                           when '1' then 'SenderControlSet'
                           when '2' then 'SenderSet'
                           when '3' then 'ReceiverSet'
                           when '4' then 'ReceiverControlSet'
                           when '5' then 'CycleSenderControlSet'
                           else '' end as abap.char(24) ) as setkind_text,
      h.cyc_area,
      h.kokrs,
      k.field,
      k.setname,
      k.setid,
      k.valmin,
      k.valmax,
      cast( case when k.setname <> '' then 'SET'
                 when k.valmax  <> '' then 'RANGE'
                 else 'SINGLE' end as abap.char(6) )   as val_type
}
