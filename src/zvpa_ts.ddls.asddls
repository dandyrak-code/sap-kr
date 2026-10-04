@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'COPA TS'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZVPA_TS as select from tkb9c
    inner join   tkb9g on  tkb9g.ersch = tkb9c.ersch
                       and tkb9g.erzuo = tkb9c.erzuo
    -- value field assignment (TKB9F) is keyed by operating concern, derived from the controlling area
    inner join   tka01 on  tka01.kokrs = tkb9g.kokrs
    left outer join tkb9f on  tkb9f.ersch = tkb9c.ersch
                          and tkb9f.erzuo = tkb9c.erzuo
                          and tkb9f.erkrs = tka01.erkrs
    left outer to one join tkb9b on  tkb9b.spras = $session.system_language
                                 and tkb9b.ersch = tkb9c.ersch
    left outer to one join tkb9d on  tkb9d.spras = $session.system_language
                                 and tkb9d.ersch = tkb9c.ersch
                                 and tkb9d.erzuo = tkb9c.erzuo
{
  key tkb9c.ersch,
  key tkb9c.erzuo,
  key tkb9g.kokrs,
  key tkb9f.mwkz,
  key tkb9f.fvkz,
      tkb9b.stext as ersch_text,
      tkb9d.ztext as erzuo_text,
      tkb9c.fakmg,
      tkb9g.class,
      tkb9g.setnr,
      tkb9g.valmin,
      tkb9g.valmax,
      tkb9g.abkat,
      tkb9g.bemot,
      tkb9g.recind,
      tka01.erkrs,
      tkb9f.wrtfld,
      tkb9f.ktopl,
      tkb9f.saknr
}
where
  tkb9g.kokrs = 'K100'


