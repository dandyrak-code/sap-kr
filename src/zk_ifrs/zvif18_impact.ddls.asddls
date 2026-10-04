@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - CO config changes AS-IS to TO-BE'
-- For every mapped old account: each CO configuration object that uses it, whether the new
-- account is already picked up by the same object / assignment / role, and the action.
--   CHECK_ONLY      new account already included; only decide whether the old one stays
--   CHANGE_RANGE    old account comes from a from-to range; extend or add a range line
--   CHANGE_GROUP    old account comes from a group (SETNR); add the new account to the group
--   REPLACE_ACCOUNT single account field (assessment / settlement cost element); replace it
-- A mapping with a company code only applies to that company's controlling area.
define view entity ZVIF18_IMPACT
  as select distinct from ZVIF18_MAP as m
    inner join   ZVIF18_USAGE as u   on  u.ktopl = m.ktopl
                                     and u.saknr = m.saknr_old
    left outer join tka02 as t2      on  t2.bukrs = m.bukrs
                                     and t2.kokrs = u.kokrs
    left outer join ZVIF18_USAGE as un on  un.ktopl      = m.ktopl
                                       and un.saknr      = m.saknr_new
                                       and un.usage_area = u.usage_area
                                       and un.kokrs      = u.kokrs
                                       and un.obj_id     = u.obj_id
                                       and un.obj_sub    = u.obj_sub
                                       and un.acct_role  = u.acct_role
                                       and un.extra      = u.extra
{
  key m.ktopl,
  key m.bukrs,
  key m.saknr_old,
  key m.saknr_new,
  key u.usage_area,
  key u.kokrs,
  key u.obj_id,
  key u.obj_sub,
  key u.acct_role,
  key u.extra,
  key u.src_type,
  key u.setnr,
      m.old_txt20,
      m.new_txt20,
      m.ifrs18_cat,
      m.new_missing,
      u.obj_text,
      u.valid_from,
      cast( case when un.saknr is not null then 'X' else '' end as abap.char(1) ) as new_covered,
      cast( case when un.saknr is not null then 'CHECK_ONLY'
                 when u.src_type = 'RANGE' then 'CHANGE_RANGE'
                 when u.src_type = 'SET'   then 'CHANGE_GROUP'
                 else 'REPLACE_ACCOUNT' end as abap.char(16) )                  as action
}
where
     m.bukrs = ''
  or u.kokrs = ''
  or t2.bukrs is not null
