@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@EndUserText.label: 'IFRS18 - Where each account is used in CO'
-- One row per account and CO configuration object that uses it:
-- CYCLE (cycle / segment), ALLOC (allocation structure / assignment), PATS (PA transfer
-- structure / assignment) and GROUP (cost element group membership).
-- EXTRA: cycle area, receiver category (settlement CE) or PA value field.
define view entity ZVIF18_USAGE
  as select from ZVIF18_CYC_ACCT as a
    inner join   tka01 on tka01.kokrs = a.kokrs
    left outer to one join ZVIF18_CYC_HDR as h on  h.tab   = a.tab
                                               and h.cycle = a.cycle
                                               and h.sdate = a.sdate
{
  key tka01.ktopl                                   as ktopl,
  key a.saknr,
  key cast( 'CYCLE' as abap.char(6) )               as usage_area,
  key cast( a.kokrs as kokrs )                      as kokrs,
  key cast( a.cycle as abap.char(24) )              as obj_id,
  key cast( a.seqnr as abap.char(10) )              as obj_sub,
  key cast( a.acct_role as abap.char(24) )          as acct_role,
  key cast( a.cyc_area as abap.char(30) )           as extra,
  key a.src_type,
  key cast( a.setname as abap.char(24) )            as setnr,
      a.sdate                                        as valid_from,
      cast( h.cycle_text as abap.char(40) )         as obj_text
}

union

  select from ZVIF18_ALLOC_ACCT as a
    inner join   tka01 on tka01.kokrs = a.kokrs
{
  key tka01.ktopl                                   as ktopl,
  key a.saknr,
  key cast( 'ALLOC' as abap.char(6) )               as usage_area,
  key cast( a.kokrs as kokrs )                      as kokrs,
  key cast( a.absch as abap.char(24) )              as obj_id,
  key cast( a.abzuo as abap.char(10) )              as obj_sub,
  key cast( a.acct_role as abap.char(24) )          as acct_role,
  key cast( a.rcv_cat as abap.char(30) )            as extra,
  key a.src_type,
  key cast( a.setnr as abap.char(24) )              as setnr,
      cast( '00000000' as abap.dats )               as valid_from,
      cast( a.absch_text as abap.char(40) )         as obj_text
}

union

  select from ZVIF18_PATS_ACCT as a
    inner join   tka01 on tka01.kokrs = a.kokrs
{
  key tka01.ktopl                                   as ktopl,
  key a.saknr,
  key cast( 'PATS' as abap.char(6) )                as usage_area,
  key cast( a.kokrs as kokrs )                      as kokrs,
  key cast( a.ersch as abap.char(24) )              as obj_id,
  key cast( a.erzuo as abap.char(10) )              as obj_sub,
  key cast( 'Source' as abap.char(24) )             as acct_role,
  key cast( a.wrtfld as abap.char(30) )             as extra,
  key a.src_type,
  key cast( a.setnr as abap.char(24) )              as setnr,
      cast( '00000000' as abap.dats )               as valid_from,
      cast( a.ersch_text as abap.char(40) )         as obj_text
}

union

  -- cost element group membership (subclass is the chart of accounts or the controlling area)
  select from ZVIF18_SET_OBJ as s
    left outer to one join tka01 on tka01.kokrs = s.subclass
{
  key case when tka01.ktopl is null then cast( substring( s.subclass, 1, 4 ) as ktopl )
           else tka01.ktopl end                     as ktopl,
  key cast( s.obj_id as saknr )                     as saknr,
  key cast( 'GROUP' as abap.char(6) )               as usage_area,
  key case when tka01.kokrs is null then cast( '' as kokrs )
           else tka01.kokrs end                     as kokrs,
  key cast( s.setname as abap.char(24) )            as obj_id,
  key cast( '' as abap.char(10) )                   as obj_sub,
  key cast( 'GroupMember' as abap.char(24) )        as acct_role,
  key cast( '' as abap.char(30) )                   as extra,
  key cast( 'SET' as abap.char(5) )                 as src_type,
  key cast( s.setname as abap.char(24) )            as setnr,
      cast( '00000000' as abap.dats )               as valid_from,
      cast( s.set_text as abap.char(40) )           as obj_text
}
where
      s.setclass = '0102'
  and s.obj_type = 'ACCT'
