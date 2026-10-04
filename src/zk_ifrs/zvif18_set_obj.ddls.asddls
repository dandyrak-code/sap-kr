@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@EndUserText.label: 'IFRS18 - Set members: accounts / cost centers'
-- Expands ZVIF18_SET_EXP ranges into single objects. Only include lines (VALSIGN = 'I')
-- with a from-to range or a single value are expanded; exclusions and patterns are ignored.
define view entity ZVIF18_SET_OBJ
  -- cost element groups (0102): the subclass is the chart of accounts or the controlling area
  as select from ZVIF18_SET_EXP as e
    left outer to one join tka01 on tka01.kokrs = e.subclass
    inner join   ska1 on  (    ska1.ktopl = e.subclass
                            or ska1.ktopl = tka01.ktopl )
                      and ska1.saknr >= e.valfrom
                      and (    ska1.saknr <= e.valto
                            or ( e.valto = '' and ska1.saknr = e.valfrom ) )
    left outer to one join skat on  skat.spras = $session.system_language
                                and skat.ktopl = ska1.ktopl
                                and skat.saknr = ska1.saknr
{
  key e.setclass,
  key e.subclass,
  key e.setname,
  key cast( 'ACCT' as abap.char(4) )          as obj_type,
  key cast( ska1.saknr as abap.char(10) )     as obj_id,
      cast( ska1.ktopl as abap.char(4) )      as obj_scope,
      cast( skat.txt20 as abap.char(40) )     as obj_text,
      e.set_text
}
where
      e.setclass = '0102'
  and e.valsign  = 'I'

union

  -- cost center groups (0101): the subclass is the controlling area
  select from ZVIF18_SET_EXP as e
    inner join   csks on  csks.kokrs = e.subclass
                      and csks.datbi = '99991231'
                      and csks.kostl >= e.valfrom
                      and (    csks.kostl <= e.valto
                            or ( e.valto = '' and csks.kostl = e.valfrom ) )
    left outer to one join cskt on  cskt.spras = $session.system_language
                                and cskt.kokrs = csks.kokrs
                                and cskt.kostl = csks.kostl
                                and cskt.datbi = csks.datbi
{
  key e.setclass,
  key e.subclass,
  key e.setname,
  key cast( 'CCTR' as abap.char(4) )          as obj_type,
  key cast( csks.kostl as abap.char(10) )     as obj_id,
      cast( csks.kokrs as abap.char(4) )      as obj_scope,
      cast( cskt.ktext as abap.char(40) )     as obj_text,
      e.set_text
}
where
      e.setclass = '0101'
  and e.valsign  = 'I'
