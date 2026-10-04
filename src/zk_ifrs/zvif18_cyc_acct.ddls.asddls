@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@EndUserText.label: 'IFRS18 - Accounts used in allocation cycles'
-- One row per G/L account (cost element) a cycle segment uses, by role: cost element ranges or
-- groups in the sender/receiver/tracing definitions, and the segment's assessment cost element.
define view entity ZVIF18_CYC_ACCT
  -- 1) cost element range or single value in the segment criteria
  as select from ZVIF18_CYC_KEY as k
    inner join   tka01 on tka01.kokrs = k.kokrs
    inner join   ska1  on  ska1.ktopl = tka01.ktopl
                       and ska1.saknr >= k.valmin
                       and (    ska1.saknr <= k.valmax
                             or ( k.valmax = '' and ska1.saknr = k.valmin ) )
    left outer to one join skat on  skat.spras = $session.system_language
                                and skat.ktopl = ska1.ktopl
                                and skat.saknr = ska1.saknr
{
  key k.tab,
  key k.cycle,
  key k.sdate,
  key k.seqnr,
  key k.setkind_text                        as acct_role,
  key cast( ska1.saknr as saknr )           as saknr,
      cast( 'RANGE' as abap.char(5) )       as src_type,
      cast( '' as abap.char(24) )           as setname,
      k.cyc_area,
      k.kokrs,
      cast( skat.txt20 as abap.char(20) )   as txt20
}
where
      ( k.field = 'KSTAR' or k.field = 'RACCT' )
  and k.setname = ''

union

  -- 2) cost element group in the segment criteria
  select from ZVIF18_CYC_KEY as k
    inner join   tka01 on tka01.kokrs = k.kokrs
    inner join   ZVIF18_SET_OBJ as s on  s.setclass = '0102'
                                     and s.obj_type = 'ACCT'
                                     and s.setname  = k.setname
                                     and (    s.subclass = k.kokrs
                                           or s.subclass = tka01.ktopl )
{
  key k.tab,
  key k.cycle,
  key k.sdate,
  key k.seqnr,
  key k.setkind_text                        as acct_role,
  key cast( s.obj_id as saknr )             as saknr,
      cast( 'SET' as abap.char(5) )         as src_type,
      cast( k.setname as abap.char(24) )    as setname,
      k.cyc_area,
      k.kokrs,
      cast( s.obj_text as abap.char(20) )   as txt20
}
where
      ( k.field = 'KSTAR' or k.field = 'RACCT' )
  and k.setname <> ''

union

  -- 3) assessment cost element of the segment
  select from ZVIF18_CYC_SEG as g
    inner join   tka01 on tka01.kokrs = g.kokrs
    left outer to one join skat on  skat.spras = $session.system_language
                                and skat.ktopl = tka01.ktopl
                                and skat.saknr = g.asacc
{
  key g.tab,
  key g.cycle,
  key g.sdate,
  key g.seqnr,
  key cast( 'AssessmentCostElement' as abap.char(24) ) as acct_role,
  key cast( g.asacc as saknr )              as saknr,
      cast( 'ASACC' as abap.char(5) )       as src_type,
      cast( '' as abap.char(24) )           as setname,
      g.cyc_area,
      g.kokrs,
      cast( skat.txt20 as abap.char(20) )   as txt20
}
where
  g.asacc <> ''
