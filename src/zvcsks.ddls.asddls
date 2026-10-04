@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Cost Center View'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZVCSKS as select from csks as a
join cskt as b
on a.kostl = b.kostl
and b.spras = $session.system_language
{
   key a.kokrs, 
   key a.kostl,
   key a.datbi,
   b.ltext, 
   a.bukrs, 
   a.gsber, 
   a.kosar, 
   a.prctr, 
   a.ersda, 
   a.usnam
}
