SELECT z.kstar, z.txt50, z.katyp,
       z.ersch, z.ersch_text, z.erzuo, z.erzuo_text,
       z.src, z.grp, z.wrtfld, z.vf_text,
       CASE WHEN z.erzuo IS NULL THEN '1_MISSING'
            WHEN z.min_zuo <> z.max_zuo THEN '2_DUP'
            WHEN COALESCE(RTRIM(z.wrtfld), '') = '' THEN '3_NO_VF'
            ELSE '4_OK' END AS status,
       CASE WHEN z.katyp IN ('11', '12') THEN 'A'
            WHEN z.katyp = '01' THEN 'B'
            ELSE 'C' END AS priority,
       CASE WHEN z.any_hit = 1 THEN 'Y' ELSE 'N' END AS mapped_any_ts
  FROM (
        SELECT ce.kstar, ce.txt50, ce.katyp,
               ts.ersch, tb.stext AS ersch_text,
               h.erzuo, td.ztext AS erzuo_text,
               h.src, h.grp,
               f.wrtfld, vt.ddtext AS vf_text,
               MIN(h.erzuo) OVER (PARTITION BY ce.kstar, ts.ersch) AS min_zuo,
               MAX(h.erzuo) OVER (PARTITION BY ce.kstar, ts.ersch) AS max_zuo,
               MAX(CASE WHEN h.erzuo IS NULL THEN 0 ELSE 1 END) OVER (PARTITION BY ce.kstar) AS any_hit
          FROM (
                SELECT c.mandt, c.kstar, c.katyp, o.erkrs, t.txt50
                  FROM cskb c
                  JOIN tka01 o ON o.mandt = c.mandt AND o.kokrs = c.kokrs
                  LEFT JOIN skat t ON t.mandt = c.mandt AND t.ktopl = o.ktopl
                                  AND t.saknr = c.kstar AND t.spras = '3'
                 WHERE c.mandt = SESSION_CONTEXT('CLIENT')
                   AND c.kokrs = '1000'
                   AND c.datbi >= TO_VARCHAR(CURRENT_DATE, 'YYYYMMDD')
                   AND c.kstar >= '0040000000'
               ) ce
          JOIN (
                SELECT g.mandt, g.ersch FROM tkb9g g
                 WHERE g.mandt = SESSION_CONTEXT('CLIENT') AND g.kokrs = '1000'
                UNION
                SELECT e.mandt, e.ersch FROM tkb9e e
                 WHERE e.mandt = SESSION_CONTEXT('CLIENT') AND e.kokrs = '1000'
               ) ts ON ts.mandt = ce.mandt
          LEFT JOIN (
                SELECT s.mandt, s.ersch, s.erzuo,
                       CASE WHEN RTRIM(s.setnr) <> '' THEN 'GROUP' ELSE 'RANGE' END AS src,
                       RTRIM(s.setnr) AS grp,
                       CASE WHEN RTRIM(s.setnr) <> '' THEN x.valfrom ELSE s.valmin END AS valfrom,
                       CASE WHEN RTRIM(s.setnr) <> '' THEN x.valto
                            ELSE COALESCE(NULLIF(RTRIM(s.valmax), ''), s.valmin) END AS valto
                  FROM (
                        SELECT g.mandt, g.ersch, g.erzuo,
                               CAST(g.setnr AS NVARCHAR(60)) AS setnr,
                               CAST(g.valmin AS NVARCHAR(10)) AS valmin,
                               CAST(g.valmax AS NVARCHAR(10)) AS valmax
                          FROM tkb9g g
                         WHERE g.mandt = SESSION_CONTEXT('CLIENT') AND g.kokrs = '1000'
                           AND (RTRIM(g.setnr) <> '' OR RTRIM(g.valmin) <> '')
                        UNION ALL
                        SELECT e.mandt, e.ersch, e.erzuo,
                               CAST(e.setnr AS NVARCHAR(60)),
                               CAST('' AS NVARCHAR(10)),
                               CAST('' AS NVARCHAR(10))
                          FROM tkb9e e
                         WHERE e.mandt = SESSION_CONTEXT('CLIENT') AND e.kokrs = '1000'
                           AND RTRIM(e.setnr) <> ''
                           AND (RTRIM(e.fname) = '' OR e.fname = 'KSTAR')
                       ) s
                  JOIN tka01 o2 ON o2.mandt = s.mandt AND o2.kokrs = '1000'
                  LEFT JOIN (
                        SELECT h0.mandt, h0.setclass AS r_cls, h0.subclass AS r_sub, h0.setname AS r_set,
                               l.valfrom, COALESCE(NULLIF(RTRIM(l.valto), ''), l.valfrom) AS valto
                          FROM setheader h0
                          JOIN setleaf l ON l.mandt = h0.mandt AND l.setclass = h0.setclass
                                        AND l.subclass = h0.subclass AND l.setname = h0.setname
                         WHERE h0.mandt = SESSION_CONTEXT('CLIENT') AND h0.setclass = '0102' AND l.valsign = 'I'
                        UNION ALL
                        SELECT n1.mandt, n1.setclass, n1.subclass, n1.setname,
                               l.valfrom, COALESCE(NULLIF(RTRIM(l.valto), ''), l.valfrom)
                          FROM setnode n1
                          JOIN setleaf l ON l.mandt = n1.mandt AND l.setclass = n1.subsetcls
                                        AND l.subclass = n1.subsetscls AND l.setname = n1.subsetname
                         WHERE n1.mandt = SESSION_CONTEXT('CLIENT') AND n1.setclass = '0102' AND l.valsign = 'I'
                        UNION ALL
                        SELECT n1.mandt, n1.setclass, n1.subclass, n1.setname,
                               l.valfrom, COALESCE(NULLIF(RTRIM(l.valto), ''), l.valfrom)
                          FROM setnode n1
                          JOIN setnode n2 ON n2.mandt = n1.mandt AND n2.setclass = n1.subsetcls
                                         AND n2.subclass = n1.subsetscls AND n2.setname = n1.subsetname
                          JOIN setleaf l ON l.mandt = n2.mandt AND l.setclass = n2.subsetcls
                                        AND l.subclass = n2.subsetscls AND l.setname = n2.subsetname
                         WHERE n1.mandt = SESSION_CONTEXT('CLIENT') AND n1.setclass = '0102' AND l.valsign = 'I'
                        UNION ALL
                        SELECT n1.mandt, n1.setclass, n1.subclass, n1.setname,
                               l.valfrom, COALESCE(NULLIF(RTRIM(l.valto), ''), l.valfrom)
                          FROM setnode n1
                          JOIN setnode n2 ON n2.mandt = n1.mandt AND n2.setclass = n1.subsetcls
                                         AND n2.subclass = n1.subsetscls AND n2.setname = n1.subsetname
                          JOIN setnode n3 ON n3.mandt = n2.mandt AND n3.setclass = n2.subsetcls
                                         AND n3.subclass = n2.subsetscls AND n3.setname = n2.subsetname
                          JOIN setleaf l ON l.mandt = n3.mandt AND l.setclass = n3.subsetcls
                                        AND l.subclass = n3.subsetscls AND l.setname = n3.subsetname
                         WHERE n1.mandt = SESSION_CONTEXT('CLIENT') AND n1.setclass = '0102' AND l.valsign = 'I'
                       ) x
                    ON RTRIM(s.setnr) <> ''
                   AND x.mandt = s.mandt
                   AND (   (x.r_set = RTRIM(s.setnr) AND x.r_sub IN (o2.kokrs, o2.ktopl))
                        OR RTRIM(x.r_cls) || RTRIM(x.r_sub) || RTRIM(x.r_set) = RTRIM(s.setnr))
               ) h ON h.mandt = ce.mandt AND h.ersch = ts.ersch
                  AND ce.kstar BETWEEN h.valfrom AND h.valto
          LEFT JOIN tkb9b tb ON tb.mandt = ts.mandt AND tb.spras = '3' AND tb.ersch = ts.ersch
          LEFT JOIN tkb9d td ON td.mandt = ts.mandt AND td.spras = '3'
                            AND td.ersch = h.ersch AND td.erzuo = h.erzuo
          LEFT JOIN tkb9f f ON f.mandt = ts.mandt AND f.ersch = h.ersch
                           AND f.erzuo = h.erzuo AND f.erkrs = ce.erkrs
          LEFT JOIN dd03l d3 ON d3.tabname = 'CE1' || RTRIM(ce.erkrs) AND d3.fieldname = f.wrtfld
                            AND d3.as4local = 'A' AND d3.as4vers = '0000'
          LEFT JOIN dd04t vt ON vt.rollname = d3.rollname AND vt.ddlanguage = '3'
                            AND vt.as4local = 'A' AND vt.as4vers = '0000'
       ) z
 ORDER BY status, z.kstar, z.ersch, z.erzuo
