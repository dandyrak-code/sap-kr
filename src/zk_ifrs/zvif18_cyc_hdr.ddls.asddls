@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Allocation cycle header'
-- CCA/PA assessment and distribution cycles. Classic CCA cycles keep the controlling area in the
-- cycle key-field table T811K (segment 0000) instead of T811C-KOKRS, so both are read.
define view entity ZVIF18_CYC_HDR
  as select from t811c as c
    left outer to one join t811k as kk on  kk.tab     = c.tab
                                        and kk.cycle   = c.cycle
                                        and kk.sdate   = c.sdate
                                        and kk.seqnr   = '0000'
                                        and kk.setkind = '0'
                                        and kk.field   = 'KOKRS'
    left outer to one join t811k as kv on  kv.tab     = c.tab
                                        and kv.cycle   = c.cycle
                                        and kv.sdate   = c.sdate
                                        and kv.seqnr   = '0000'
                                        and kv.setkind = '0'
                                        and kv.field   = 'VERSN'
    left outer to one join t811l as t  on  t.tab   = c.tab
                                        and t.cycle = c.cycle
                                        and t.sdate = c.sdate
                                        and t.seqnr = '0000'
                                        and t.langu = $session.system_language
{
  key c.tab,
  key c.cycle,
  key c.sdate,
      c.edate,
      t.txt                                              as cycle_text,
      cast( case when c.erkrs <> ''   then 'PA'
                 when c.tab   = 'CCSS' then 'CCA'
                 else 'OTHER' end as abap.char(5) )      as cyc_area,
      case when c.kokrs <> '' then c.kokrs
           else cast( substring( kk.valmin, 1, 4 ) as kokrs ) end as kokrs,
      cast( substring( kv.valmin, 1, 3 ) as versn )      as versn,
      c.erkrs,
      c.rbukrs,
      c.rldnr,
      c.ipknz,
      c.alart,
      cast( case c.alart when 'U' then 'Assessment'
                         when 'V' then 'Distribution'
                         when 'P' then 'Periodic reposting'
                         when 'C' then 'Cross Company Assessment'
                         else '' end as abap.char(30) ) as alart_text,
      c.category,
      c.cyclename,
      c.lastexec,
      c.lexecby,
      c.moddate,
      c.moduser
}
