@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Allocation structure settlement CE'
-- Settlement cost element per receiver category (KS cost center, OR order, EO profitability
-- segment, PR WBS, ...). BY_COST_ELEMENT = X settles with the original cost element instead.
define view entity ZVIF18_ALLOC_RCV
  as select from tkb6
    left outer to one join tka01          on  tka01.kokrs = tkb6.kokrs
    left outer to one join tkb5b as bt    on  bt.spras = $session.system_language
                                          and bt.absch = tkb6.absch
    left outer to one join tkb5d as dt    on  dt.spras = $session.system_language
                                          and dt.absch = tkb6.absch
                                          and dt.abzuo = tkb6.abzuo
    left outer to one join skat           on  skat.spras = $session.system_language
                                          and skat.ktopl = tka01.ktopl
                                          and skat.saknr = tkb6.kstar
{
  key tkb6.absch,
  key tkb6.abzuo,
  key tkb6.kokrs,
  key tkb6.emtyp,
      bt.stext     as absch_text,
      dt.ztext     as abzuo_text,
      tkb6.kstar   as settle_ce,
      skat.txt20   as settle_ce_txt20,
      tkb6.kartg   as by_cost_element,
      tkb6.recid,
      tkb6.mrule
}
