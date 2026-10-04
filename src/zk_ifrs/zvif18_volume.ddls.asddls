@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'IFRS18 - Posting volume per account'
-- Leading-ledger postings per company code, fiscal year and account: amount, number of lines,
-- last posting date and lines carrying a CO object. Read it with a company code / year filter.
define view entity ZVIF18_VOLUME
  as select from acdoca as a
    inner join   finsc_ledger as l on  l.rldnr    = a.rldnr
                                   and l.xleading = 'X'
    left outer to one join skat on  skat.spras = $session.system_language
                                and skat.ktopl = a.ktopl
                                and skat.saknr = a.racct
{
  key a.rbukrs,
  key a.gjahr,
  key a.racct,
  key a.rhcur,
      a.ktopl,
      skat.txt20,
      count(*)                                                    as line_cnt,
      @Semantics.amount.currencyCode: 'rhcur'
      sum( a.hsl )                                                as hsl_net,
      -- lines that do not match return NULL, which SUM skips
      @Semantics.amount.currencyCode: 'rhcur'
      sum( case a.drcrk when 'S' then a.hsl end )                 as hsl_debit,
      @Semantics.amount.currencyCode: 'rhcur'
      sum( case a.drcrk when 'H' then a.hsl end )                 as hsl_credit,
      sum( case when a.rcntr      <> ''
                  or a.paobjnr    <> ''
                  or a.aufnr      <> ''
                  or a.ps_psp_pnr <> '00000000' then 1 else 0 end ) as co_line_cnt,
      max( a.budat )                                              as last_budat
}
group by
  a.rbukrs,
  a.gjahr,
  a.racct,
  a.rhcur,
  a.ktopl,
  skat.txt20
