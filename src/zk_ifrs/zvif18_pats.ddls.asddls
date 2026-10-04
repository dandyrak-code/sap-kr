@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@EndUserText.label: 'IFRS18 - PA transfer structure'
-- PA transfer structure assignments, source per controlling area and the value field per
-- operating concern. Two source tables: TKB9G (range or group) and TKB9E (group per field).
define view entity ZVIF18_PATS
  as select from tkb9c as c
    inner join   tkb9g as g on  g.ersch = c.ersch
                            and g.erzuo = c.erzuo
    inner join   tka01      on  tka01.kokrs = g.kokrs
    left outer join tkb9f as f on  f.ersch = c.ersch
                               and f.erzuo = c.erzuo
                               and f.erkrs = tka01.erkrs
    left outer to one join tkb9b as bt on  bt.spras = $session.system_language
                                       and bt.ersch = c.ersch
    left outer to one join tkb9d as dt on  dt.spras = $session.system_language
                                       and dt.ersch = c.ersch
                                       and dt.erzuo = c.erzuo
{
  key c.ersch,
  key c.erzuo,
  key g.kokrs,
  key cast( 'TKB9G' as abap.char(5) )      as src_table,
  key cast( '' as abap.char(10) )          as fname,
  key f.mwkz,
  key f.fvkz,
      bt.stext                              as ersch_text,
      dt.ztext                              as erzuo_text,
      tka01.erkrs,
      g.class,
      cast( g.setnr as abap.char(15) )     as setnr,
      cast( g.valmin as abap.char(40) )    as valmin,
      cast( g.valmax as abap.char(40) )    as valmax,
      cast( case when g.setnr  <> '' then 'SET'
                 when g.valmin <> '' then 'RANGE'
                 else '' end as abap.char(5) ) as src_type,
      f.wrtfld
}

union all

  select from tkb9c as c
    inner join   tkb9e as e on  e.ersch = c.ersch
                            and e.erzuo = c.erzuo
    inner join   tka01      on  tka01.kokrs = e.kokrs
    left outer join tkb9f as f on  f.ersch = c.ersch
                               and f.erzuo = c.erzuo
                               and f.erkrs = tka01.erkrs
    left outer to one join tkb9b as bt on  bt.spras = $session.system_language
                                       and bt.ersch = c.ersch
    left outer to one join tkb9d as dt on  dt.spras = $session.system_language
                                       and dt.ersch = c.ersch
                                       and dt.erzuo = c.erzuo
{
  key c.ersch,
  key c.erzuo,
  key e.kokrs,
  key cast( 'TKB9E' as abap.char(5) )      as src_table,
  key cast( e.fname as abap.char(10) )     as fname,
  key f.mwkz,
  key f.fvkz,
      bt.stext                              as ersch_text,
      dt.ztext                              as erzuo_text,
      tka01.erkrs,
      e.class,
      cast( e.setnr as abap.char(15) )     as setnr,
      cast( '' as abap.char(40) )          as valmin,
      cast( '' as abap.char(40) )          as valmax,
      cast( 'SET' as abap.char(5) )        as src_type,
      f.wrtfld
}
