@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Allocation cycle segment'
-- Everything IFRS18 can touch in a segment: assessment cost element, allocation structure,
-- PA transfer structure and PA value fields.
define view entity ZVIF18_CYC_SEG
  as select from t811s as s
    inner join   ZVIF18_CYC_HDR as h on  h.tab   = s.tab
                                     and h.cycle = s.cycle
                                     and h.sdate = s.sdate
    left outer to one join t811l as t  on  t.tab   = s.tab
                                        and t.cycle = s.cycle
                                        and t.sdate = s.sdate
                                        and t.seqnr = s.seqnr
                                        and t.langu = $session.system_language
    left outer to one join tkb5b as ab on  ab.spras = $session.system_language
                                        and ab.absch = s.absch
    left outer to one join tkb9b as eb on  eb.spras = $session.system_language
                                        and eb.ersch = s.ersch
{
  key s.tab,
  key s.cycle,
  key s.sdate,
  key s.seqnr,
      s.name     as seg_name,
      t.txt      as seg_text,
      h.cyc_area,
      h.kokrs,
      h.erkrs,
      h.alart,
      s.active,
      s.srule,
      cast( case s.srule when '1' then 'Posted amounts'
                         when '2' then 'Fixed amounts'
                         when '3' then 'Fixed rates'
                         else '' end as abap.char(20) ) as srule_text,
      s.rrule,
      cast( case s.rrule when '1' then 'Variable portions'
                         when '2' then 'Fixed amounts'
                         when '3' then 'Fixed percentages'
                         when '4' then 'Fixed portions'
                         else '' end as abap.char(20) ) as rrule_text,
      s.spercent,
      s.asacc,
      s.absch,
      ab.stext   as absch_text,
      s.ersch,
      eb.stext   as ersch_text,
      s.pafldf,
      s.pafldg,
      s.sset,
      s.rset,
      s.scset,
      s.rcset,
      s.mrule
}
