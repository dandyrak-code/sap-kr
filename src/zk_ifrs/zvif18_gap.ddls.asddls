@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@EndUserText.label: 'IFRS18 - Gaps in CO config for new accounts'
-- NEW_ACCT_MISSING      mapped new account does not exist in the chart of accounts yet
-- NEW_NOT_IN_CO_CONFIG  old account is used by a cycle / allocation structure / PA transfer
--                       structure, the new account by none of them (silently not allocated)
-- PATS_NO_VALUE_FIELD   PA transfer structure source without a value field for the op. concern
define view entity ZVIF18_GAP
  as select from ZVIF18_MAP as m
{
  key cast( 'NEW_ACCT_MISSING' as abap.char(20) )  as gap_type,
  key m.ktopl,
  key m.bukrs,
  key cast( m.saknr_new as saknr )                 as saknr,
  key cast( m.saknr_old as saknr )                 as saknr_ref,
  key cast( '' as kokrs )                          as kokrs,
  key cast( '' as abap.char(24) )                  as obj_id,
  key cast( '' as abap.char(10) )                  as obj_sub,
      cast( 'New account is not in the chart of accounts' as abap.char(60) ) as gap_text
}
where
  m.new_missing = 'X'

union

  select from ZVIF18_MAP as m
    inner join   ZVIF18_USAGE as uo   on  uo.ktopl      = m.ktopl
                                      and uo.saknr      = m.saknr_old
                                      and uo.usage_area <> 'GROUP'
    left outer join ZVIF18_USAGE as un on  un.ktopl      = m.ktopl
                                       and un.saknr      = m.saknr_new
                                       and un.usage_area <> 'GROUP'
{
  key cast( 'NEW_NOT_IN_CO_CONFIG' as abap.char(20) ) as gap_type,
  key m.ktopl,
  key m.bukrs,
  key cast( m.saknr_new as saknr )                 as saknr,
  key cast( m.saknr_old as saknr )                 as saknr_ref,
  key cast( '' as kokrs )                          as kokrs,
  key cast( '' as abap.char(24) )                  as obj_id,
  key cast( '' as abap.char(10) )                  as obj_sub,
      cast( 'Old account is in CO allocation config, new account in none' as abap.char(60) ) as gap_text
}
where
  un.saknr is null

union

  select from ZVIF18_PATS as p
    inner join   tka01 on tka01.kokrs = p.kokrs
{
  key cast( 'PATS_NO_VALUE_FIELD' as abap.char(20) ) as gap_type,
  key tka01.ktopl                                  as ktopl,
  key cast( '' as bukrs )                          as bukrs,
  key cast( '' as saknr )                          as saknr,
  key cast( '' as saknr )                          as saknr_ref,
  key cast( p.kokrs as kokrs )                     as kokrs,
  key cast( p.ersch as abap.char(24) )             as obj_id,
  key cast( p.erzuo as abap.char(10) )             as obj_sub,
      cast( 'PA transfer structure source has no value field' as abap.char(60) ) as gap_text
}
where
  p.wrtfld is null
