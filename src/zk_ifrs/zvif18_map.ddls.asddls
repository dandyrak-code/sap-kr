@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Account mapping AS-IS to TO-BE'
define view entity ZVIF18_MAP
  as select from ztif18_map as m
    left outer to one join skat as o_txt on  o_txt.spras = $session.system_language
                                         and o_txt.ktopl = m.ktopl
                                         and o_txt.saknr = m.saknr_old
    left outer to one join skat as n_txt on  n_txt.spras = $session.system_language
                                         and n_txt.ktopl = m.ktopl
                                         and n_txt.saknr = m.saknr_new
    left outer to one join ska1 as n_coa on  n_coa.ktopl = m.ktopl
                                         and n_coa.saknr = m.saknr_new
{
  key m.ktopl,
  key m.bukrs,
  key m.saknr_old,
  key m.saknr_new,
      o_txt.txt20 as old_txt20,
      n_txt.txt20 as new_txt20,
      m.ifrs18_cat,
      m.datab,
      m.remark,
      -- new account not yet created in the chart of accounts
      case when n_coa.saknr is null then 'X' else '' end as new_missing
}
