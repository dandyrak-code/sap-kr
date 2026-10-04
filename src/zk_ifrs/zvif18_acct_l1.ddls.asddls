@AbapCatalog.sqlViewName: 'ZVIF18ACCTL1'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - G/L account and cost element L1'
-- L1: classic DDIC-based CDS view for S/4HANA 1909 (ABAP 7.54). Same logic as ZVIF18_ACCT.
define view ZVIF18_ACCT_L1
  as select from skb1
    inner join   t001  on  t001.bukrs = skb1.bukrs
    inner join   ska1  on  ska1.ktopl = t001.ktopl
                       and ska1.saknr = skb1.saknr
    left outer join skat  on  skat.spras = $session.system_language
                                 and skat.ktopl = t001.ktopl
                                 and skat.saknr = skb1.saknr
    left outer join tka02 on  tka02.bukrs = skb1.bukrs
                                 and tka02.gsber = ''
    -- CSKB is time-dependent: take the open-ended record so each account stays one row
    left outer join cskb  on  cskb.kokrs = tka02.kokrs
                                 and cskb.kstar = skb1.saknr
                                 and cskb.datbi = '99991231'
{
  key skb1.bukrs,
  key skb1.saknr,
      t001.ktopl,
      skat.txt20,
      skat.txt50,
      ska1.ktoks,
      ska1.glaccount_type,
      ska1.xbilk,
      ska1.gvtyp,
      tka02.kokrs,
      cskb.katyp,
      skb1.fstag,
      skb1.mitkz,
      skb1.xspeb,
      skb1.xloeb,
      ska1.xspeb as xspeb_coa,
      ska1.xloev as xloev_coa
}
