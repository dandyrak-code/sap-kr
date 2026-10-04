@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@EndUserText.label: 'IFRS18 - Accounts in PA transfer structures'
-- One row per G/L account a PA transfer structure assignment picks up, with its value field.
define view entity ZVIF18_PATS_ACCT
  -- 1) account range or single value
  as select from ZVIF18_PATS as p
    inner join   tka01 on tka01.kokrs = p.kokrs
    inner join   ska1  on  ska1.ktopl = tka01.ktopl
                       and ska1.saknr >= p.valmin
                       and (    ska1.saknr <= p.valmax
                             or ( p.valmax = '' and ska1.saknr = p.valmin ) )
{
  key p.ersch,
  key p.erzuo,
  key p.kokrs,
  key p.src_table,
  key p.mwkz,
  key p.fvkz,
  key cast( ska1.saknr as saknr )          as saknr,
      p.src_type,
      p.setnr,
      p.erkrs,
      p.wrtfld,
      p.ersch_text,
      p.erzuo_text
}
where
  p.src_type = 'RANGE'

union

  -- 2) account group (TKB9G group, or TKB9E group on the cost element field)
  select from ZVIF18_PATS as p
    inner join   tka01 on tka01.kokrs = p.kokrs
    inner join   ZVIF18_SET_OBJ as s on  s.setclass = '0102'
                                     and s.obj_type = 'ACCT'
                                     and s.setname  = p.setnr
                                     and (    s.subclass = p.kokrs
                                           or s.subclass = tka01.ktopl )
{
  key p.ersch,
  key p.erzuo,
  key p.kokrs,
  key p.src_table,
  key p.mwkz,
  key p.fvkz,
  key cast( s.obj_id as saknr )            as saknr,
      p.src_type,
      p.setnr,
      p.erkrs,
      p.wrtfld,
      p.ersch_text,
      p.erzuo_text
}
where
      p.src_type = 'SET'
  and ( p.fname = '' or p.fname = 'KSTAR' )
