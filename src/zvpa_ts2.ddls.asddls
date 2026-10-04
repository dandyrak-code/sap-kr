@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@EndUserText.label: 'COPA TS - accounts expanded'
define view entity ZVPA_TS2
  -- Source 1: account range entered directly in the transfer structure (TKB9G VALMIN..VALMAX)
  as select from tkb9c
    inner join   tkb9g on  tkb9g.ersch = tkb9c.ersch
                       and tkb9g.erzuo = tkb9c.erzuo
    inner join   tka01 on  tka01.kokrs = tkb9g.kokrs
    inner join   tka02 on  tka02.kokrs = tkb9g.kokrs
                       and tka02.gsber = ''
    inner join   t001  on  t001.bukrs  = tka02.bukrs
    inner join   skb1  on  skb1.bukrs  = tka02.bukrs
                       and skb1.saknr >= tkb9g.valmin
                       and (    skb1.saknr <= tkb9g.valmax
                             or ( tkb9g.valmax = '' and skb1.saknr = tkb9g.valmin ) )
    left outer join tkb9f on  tkb9f.ersch = tkb9c.ersch
                          and tkb9f.erzuo = tkb9c.erzuo
                          and tkb9f.erkrs = tka01.erkrs
    left outer to one join tkb9b on  tkb9b.spras = $session.system_language
                                 and tkb9b.ersch = tkb9c.ersch
    left outer to one join tkb9d on  tkb9d.spras = $session.system_language
                                 and tkb9d.ersch = tkb9c.ersch
                                 and tkb9d.erzuo = tkb9c.erzuo
    left outer to one join skat  on  skat.spras = $session.system_language
                                 and skat.ktopl = t001.ktopl
                                 and skat.saknr = skb1.saknr
{
  key tkb9c.ersch,
  key tkb9c.erzuo,
  key tkb9g.kokrs,
  key skb1.bukrs,
  key skb1.saknr,
  key tkb9f.mwkz,
  key tkb9f.fvkz,
      skat.txt20  as saknr_txt20,
      'RANGE'     as src_type,
      tkb9g.setnr,
      tkb9g.valmin as src_from,
      tkb9g.valmax as src_to,
      tkb9b.stext as ersch_text,
      tkb9d.ztext as erzuo_text,
      tka01.erkrs,
      tkb9f.wrtfld
}
where
      tkb9g.kokrs = 'K100'
  and tkb9g.setnr = ''

union all

  -- Source 2: account group (set) in the transfer structure, expanded via its leaves (SETLEAF)
  select from tkb9c
    inner join   tkb9g on  tkb9g.ersch = tkb9c.ersch
                       and tkb9g.erzuo = tkb9c.erzuo
    inner join   tka01 on  tka01.kokrs = tkb9g.kokrs
    inner join   tka02 on  tka02.kokrs = tkb9g.kokrs
                       and tka02.gsber = ''
    inner join   t001  on  t001.bukrs  = tka02.bukrs
    -- group subclass can be the controlling area or the chart of accounts
    inner join   setleaf on  setleaf.setclass = tkb9g.class
                         and setleaf.setname  = tkb9g.setnr
                         and (    setleaf.subclass = tkb9g.kokrs
                               or setleaf.subclass = tka01.ktopl )
                         and setleaf.valsign  = 'I'
    inner join   skb1  on  skb1.bukrs  = tka02.bukrs
                       and skb1.saknr >= setleaf.valfrom
                       and (    skb1.saknr <= setleaf.valto
                             or ( setleaf.valto = '' and skb1.saknr = setleaf.valfrom ) )
    left outer join tkb9f on  tkb9f.ersch = tkb9c.ersch
                          and tkb9f.erzuo = tkb9c.erzuo
                          and tkb9f.erkrs = tka01.erkrs
    left outer to one join tkb9b on  tkb9b.spras = $session.system_language
                                 and tkb9b.ersch = tkb9c.ersch
    left outer to one join tkb9d on  tkb9d.spras = $session.system_language
                                 and tkb9d.ersch = tkb9c.ersch
                                 and tkb9d.erzuo = tkb9c.erzuo
    left outer to one join skat  on  skat.spras = $session.system_language
                                 and skat.ktopl = t001.ktopl
                                 and skat.saknr = skb1.saknr
{
  key tkb9c.ersch,
  key tkb9c.erzuo,
  key tkb9g.kokrs,
  key skb1.bukrs,
  key skb1.saknr,
  key tkb9f.mwkz,
  key tkb9f.fvkz,
      skat.txt20  as saknr_txt20,
      'GROUP'     as src_type,
      tkb9g.setnr,
      setleaf.valfrom as src_from,
      setleaf.valto   as src_to,
      tkb9b.stext as ersch_text,
      tkb9d.ztext as erzuo_text,
      tka01.erkrs,
      tkb9f.wrtfld
}
where
      tkb9g.kokrs = 'K100'
  and tkb9g.setnr <> ''
