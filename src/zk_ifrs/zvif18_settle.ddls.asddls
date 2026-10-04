@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Settlement profile references'
-- Settlement profiles and the allocation structure / PA transfer structure they use.
define view entity ZVIF18_SETTLE
  as select from tkb1a as p
    left outer to one join tkb1b as pt on  pt.spras = $session.system_language
                                       and pt.aprof = p.aprof
    left outer to one join tkb5b as bt on  bt.spras = $session.system_language
                                       and bt.absch = p.absch
    left outer to one join tkb9b as et on  et.spras = $session.system_language
                                       and et.ersch = p.ersch
{
  key p.aprof,
      pt.ptext   as aprof_text,
      p.absch,
      bt.stext   as absch_text,
      p.ersch,
      et.stext   as ersch_text
}
