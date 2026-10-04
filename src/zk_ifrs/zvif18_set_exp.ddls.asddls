@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@EndUserText.label: 'IFRS18 - Set values expanded (3 levels)'
-- Cost center groups (0101) and cost element groups (0102): value ranges of the set itself
-- and of its sub-sets down to 3 levels. CDS has no recursion, so deeper levels are not expanded.
define view entity ZVIF18_SET_EXP
  -- level 0: values entered directly in the set
  as select from setheader as h
    inner join setleaf as l on  l.setclass = h.setclass
                            and l.subclass = h.subclass
                            and l.setname  = h.setname
    left outer to one join setheadert as t on  t.setclass = h.setclass
                                           and t.subclass = h.subclass
                                           and t.setname  = h.setname
                                           and t.langu    = $session.system_language
{
  key h.setclass,
  key h.subclass,
  key h.setname,
  key cast( '' as abap.char(24) )      as lvl1_set,
  key cast( '' as abap.char(24) )      as lvl2_set,
  key cast( '' as abap.char(24) )      as lvl3_set,
  key l.lineid,
      t.descript                        as set_text,
      cast( 0 as abap.int1 )            as lvl,
      cast( l.setname as abap.char(24) ) as leaf_set,
      l.valsign,
      l.valoption,
      l.valfrom,
      l.valto
}
where
     h.setclass = '0101'
  or h.setclass = '0102'

union all

  -- level 1
  select from setheader as h
    inner join setnode as n1 on  n1.setclass = h.setclass
                             and n1.subclass = h.subclass
                             and n1.setname  = h.setname
    inner join setleaf as l  on  l.setclass = n1.subsetcls
                             and l.subclass = n1.subsetscls
                             and l.setname  = n1.subsetname
    left outer to one join setheadert as t on  t.setclass = h.setclass
                                           and t.subclass = h.subclass
                                           and t.setname  = h.setname
                                           and t.langu    = $session.system_language
{
  key h.setclass,
  key h.subclass,
  key h.setname,
  key cast( n1.subsetname as abap.char(24) ) as lvl1_set,
  key cast( '' as abap.char(24) )            as lvl2_set,
  key cast( '' as abap.char(24) )            as lvl3_set,
  key l.lineid,
      t.descript                              as set_text,
      cast( 1 as abap.int1 )                  as lvl,
      cast( l.setname as abap.char(24) )      as leaf_set,
      l.valsign,
      l.valoption,
      l.valfrom,
      l.valto
}
where
     h.setclass = '0101'
  or h.setclass = '0102'

union all

  -- level 2
  select from setheader as h
    inner join setnode as n1 on  n1.setclass = h.setclass
                             and n1.subclass = h.subclass
                             and n1.setname  = h.setname
    inner join setnode as n2 on  n2.setclass = n1.subsetcls
                             and n2.subclass = n1.subsetscls
                             and n2.setname  = n1.subsetname
    inner join setleaf as l  on  l.setclass = n2.subsetcls
                             and l.subclass = n2.subsetscls
                             and l.setname  = n2.subsetname
    left outer to one join setheadert as t on  t.setclass = h.setclass
                                           and t.subclass = h.subclass
                                           and t.setname  = h.setname
                                           and t.langu    = $session.system_language
{
  key h.setclass,
  key h.subclass,
  key h.setname,
  key cast( n1.subsetname as abap.char(24) ) as lvl1_set,
  key cast( n2.subsetname as abap.char(24) ) as lvl2_set,
  key cast( '' as abap.char(24) )            as lvl3_set,
  key l.lineid,
      t.descript                              as set_text,
      cast( 2 as abap.int1 )                  as lvl,
      cast( l.setname as abap.char(24) )      as leaf_set,
      l.valsign,
      l.valoption,
      l.valfrom,
      l.valto
}
where
     h.setclass = '0101'
  or h.setclass = '0102'

union all

  -- level 3
  select from setheader as h
    inner join setnode as n1 on  n1.setclass = h.setclass
                             and n1.subclass = h.subclass
                             and n1.setname  = h.setname
    inner join setnode as n2 on  n2.setclass = n1.subsetcls
                             and n2.subclass = n1.subsetscls
                             and n2.setname  = n1.subsetname
    inner join setnode as n3 on  n3.setclass = n2.subsetcls
                             and n3.subclass = n2.subsetscls
                             and n3.setname  = n2.subsetname
    inner join setleaf as l  on  l.setclass = n3.subsetcls
                             and l.subclass = n3.subsetscls
                             and l.setname  = n3.subsetname
    left outer to one join setheadert as t on  t.setclass = h.setclass
                                           and t.subclass = h.subclass
                                           and t.setname  = h.setname
                                           and t.langu    = $session.system_language
{
  key h.setclass,
  key h.subclass,
  key h.setname,
  key cast( n1.subsetname as abap.char(24) ) as lvl1_set,
  key cast( n2.subsetname as abap.char(24) ) as lvl2_set,
  key cast( n3.subsetname as abap.char(24) ) as lvl3_set,
  key l.lineid,
      t.descript                              as set_text,
      cast( 3 as abap.int1 )                  as lvl,
      cast( l.setname as abap.char(24) )      as leaf_set,
      l.valsign,
      l.valoption,
      l.valfrom,
      l.valto
}
where
     h.setclass = '0101'
  or h.setclass = '0102'
