/* =====================================================================================
   [신세계푸드] PA Transfer Structure(KEI1) 원가요소 매핑 점검 SQL - S/4HANA (DB02 SQL Editor)
   기준 : 클라이언트 '100'(현장 확인 후 치환) / BUKRS '1000' / KOKRS '1000'(Q0로 확인)
   특징 : 전송구조(ERSCH)를 몰라도 됩니다 → KOKRS 1000에서 쓰는 전송구조를 모두 자동 점검
          (특정 전송구조만 보려면 Q2 맨 아래 'AND ts.ersch = 'FI'' 주석 해제)
   실행 : Q0 → Q1 → Q2 순서로 한 문장씩 실행 (문장 끝 세미콜론은 에디터에 따라 제거)
   ===================================================================================== */


/* -------------------------------------------------------------------------------------
   [Q0] 조직 확인 : 회사코드 1000 → 관리회계영역 / 계정과목표 / 운영관심영역
        → KOKRS가 1000이 아니면 아래 Q1·Q2의 '1000'(KOKRS 자리)을 치환
   ------------------------------------------------------------------------------------- */
SELECT t2.bukrs, t2.kokrs, t1.ktopl, t1.erkrs
  FROM tka02 t2
  JOIN tka01 t1 ON t1.mandt = t2.mandt AND t1.kokrs = t2.kokrs
 WHERE t2.mandt = '100'
   AND t2.bukrs = '1000';


/* -------------------------------------------------------------------------------------
   [Q1] 전송구조 원본 소스 (KEI1 화면 대조용) - 어떤 전송구조를 쓰는지 여기서 확인
   ------------------------------------------------------------------------------------- */
SELECT c.ersch, bt.stext AS ersch_text, c.erzuo, d.ztext AS erzuo_text,
       'TKB9G' AS src_tab, '' AS fname, g.valmin, g.valmax, g.setnr, f.wrtfld
  FROM tkb9c c
  JOIN tkb9g g        ON g.mandt = c.mandt AND g.ersch = c.ersch AND g.erzuo = c.erzuo
  JOIN tka01 k        ON k.mandt = g.mandt AND k.kokrs = g.kokrs
  LEFT JOIN tkb9b bt  ON bt.mandt = c.mandt AND bt.spras = '3' AND bt.ersch = c.ersch
  LEFT JOIN tkb9d d   ON d.mandt = c.mandt AND d.spras = '3' AND d.ersch = c.ersch AND d.erzuo = c.erzuo
  LEFT JOIN tkb9f f   ON f.mandt = c.mandt AND f.ersch = c.ersch AND f.erzuo = c.erzuo AND f.erkrs = k.erkrs
 WHERE c.mandt = '100' AND g.kokrs = '1000'
UNION ALL
SELECT c.ersch, bt.stext, c.erzuo, d.ztext,
       'TKB9E', e.fname, '', '', e.setnr, f.wrtfld
  FROM tkb9c c
  JOIN tkb9e e        ON e.mandt = c.mandt AND e.ersch = c.ersch AND e.erzuo = c.erzuo
  JOIN tka01 k        ON k.mandt = e.mandt AND k.kokrs = e.kokrs
  LEFT JOIN tkb9b bt  ON bt.mandt = c.mandt AND bt.spras = '3' AND bt.ersch = c.ersch
  LEFT JOIN tkb9d d   ON d.mandt = c.mandt AND d.spras = '3' AND d.ersch = c.ersch AND d.erzuo = c.erzuo
  LEFT JOIN tkb9f f   ON f.mandt = c.mandt AND f.ersch = c.ersch AND f.erzuo = c.erzuo AND f.erkrs = k.erkrs
 WHERE c.mandt = '100' AND e.kokrs = '1000'
 ORDER BY 1, 3, 5;


/* -------------------------------------------------------------------------------------
   [Q2] 메인 : (원가요소 × 사용 중 전송구조) LEFT OUTER JOIN (전송구조 전개)
   STATUS   : 1_MISSING / 2_NO_VALUEFIELD / 3_DUPLICATE / 4_OK
   PRIORITY : A = 매출·매출차감(KATYP 11·12) 누락 → FI 직접전기 시 CO-PA 누락, 반드시 확인
              B = 일반 1차원가(01 등) 누락 → 코스트센터 경유 KEU5 배부 대상이면 정상일 수 있음
              (OKB9/수동전표로 PA 세그먼트에 직접 전기되는 계정인지 확인)
   ------------------------------------------------------------------------------------- */
SELECT ts.ersch,
       ts.ersch_text,
       ce.kstar,
       ce.ktext,
       ce.katyp,
       ce.in_bukrs,                                         /* X = 회사코드 1000에 G/L 생성 */
       COALESCE(m.line_cnt, 0)                AS line_cnt,
       m.map_list,                                          /* 할당라인->값필드 */
       CASE WHEN m.kstar IS NULL  THEN '1_MISSING'
            WHEN m.vf_cnt = 0     THEN '2_NO_VALUEFIELD'
            WHEN m.line_cnt > 1   THEN '3_DUPLICATE'
            ELSE                       '4_OK'
       END                                    AS status,
       CASE WHEN m.kstar IS NOT NULL            THEN ''
            WHEN ce.katyp IN ('11', '12')       THEN 'A'
            ELSE                                     'B'
       END                                    AS priority
  FROM (
        /* ① KOKRS 1000 1차 원가요소 (현재 이후 유효분) */
        SELECT b.kstar,
               MAX(b.katyp)                                         AS katyp,
               MAX(u.ktext)                                         AS ktext,
               MAX(CASE WHEN s.saknr IS NULL THEN '' ELSE 'X' END)  AS in_bukrs
          FROM cskb b
          JOIN tka01 k      ON k.mandt = b.mandt AND k.kokrs = b.kokrs
          LEFT JOIN csku u  ON u.mandt = b.mandt AND u.spras = '3'
                           AND u.ktopl = k.ktopl AND u.kstar = b.kstar
          LEFT JOIN skb1 s  ON s.mandt = b.mandt AND s.bukrs = '1000' AND s.saknr = b.kstar
         WHERE b.mandt = '100'
           AND b.kokrs = '1000'
           AND b.katyp < '20'                                       /* 1차 원가요소만 */
           AND b.datbi >= TO_VARCHAR(CURRENT_DATE, 'YYYYMMDD')      /* 만료분까지 보려면 삭제 */
         GROUP BY b.kstar
       ) ce
 CROSS JOIN (
        /* 사용 중 전송구조 목록 */
        SELECT z.ersch, MAX(bt.stext) AS ersch_text
          FROM (
                SELECT DISTINCT ersch FROM tkb9g WHERE mandt = '100' AND kokrs = '1000'
                UNION
                SELECT DISTINCT ersch FROM tkb9e WHERE mandt = '100' AND kokrs = '1000'
               ) z
          LEFT JOIN tkb9b bt ON bt.mandt = '100' AND bt.spras = '3' AND bt.ersch = z.ersch
         GROUP BY z.ersch
       ) ts
  LEFT OUTER JOIN (
        /* ② 전송구조를 원가요소 단위로 전개 후 집계 */
        SELECT d.ersch, d.kstar,
               COUNT(*)                                          AS line_cnt,
               COUNT(CASE WHEN d.wrtfld <> '' THEN 1 END)        AS vf_cnt,
               STRING_AGG(d.erzuo || '->' || COALESCE(NULLIF(d.wrtfld, ''), '(none)'), ', '
                          ORDER BY d.erzuo)                      AS map_list
          FROM (
                SELECT DISTINCT x.ersch, x.kstar, x.erzuo, f.wrtfld
                  FROM (
                        /* ②-a 소스 = 원가요소 범위/단일값 (TKB9G) */
                        SELECT g.ersch, b.kstar, g.erzuo
                          FROM tkb9g g
                          JOIN cskb b ON b.mandt = g.mandt AND b.kokrs = g.kokrs
                                     AND b.kstar >= g.valmin
                                     AND b.kstar <= CASE WHEN g.valmax = '' THEN g.valmin ELSE g.valmax END
                         WHERE g.mandt = '100' AND g.kokrs = '1000' AND g.valmin <> ''
                        UNION ALL
                        /* ②-b 소스 = 원가요소그룹 (TKB9G.SETNR / TKB9E.SETNR) → 하위 2단계 전개 */
                        SELECT src.ersch, b.kstar, src.erzuo
                          FROM (
                                SELECT g.ersch, g.erzuo, g.setnr
                                  FROM tkb9g g
                                 WHERE g.mandt = '100' AND g.kokrs = '1000' AND g.setnr <> ''
                                UNION ALL
                                SELECT e.ersch, e.erzuo, e.setnr
                                  FROM tkb9e e
                                 WHERE e.mandt = '100' AND e.kokrs = '1000' AND e.setnr <> ''
                                   AND (e.fname = '' OR e.fname = 'KSTAR')
                               ) src
                          JOIN (
                                /* 레벨0 : 그룹 직속 값 */
                                SELECT l.setname AS root, l.valfrom AS vfrom, l.valto AS vto
                                  FROM setleaf l
                                 WHERE l.mandt = '100' AND l.setclass = '0102' AND l.valsign = 'I'
                                   AND l.subclass IN (SELECT kokrs FROM tka01 WHERE mandt = '100' AND kokrs = '1000'
                                                      UNION SELECT ktopl FROM tka01 WHERE mandt = '100' AND kokrs = '1000')
                                UNION ALL
                                /* 레벨1 */
                                SELECT n.setname, l.valfrom, l.valto
                                  FROM setnode n
                                  JOIN setleaf l ON l.mandt = n.mandt AND l.setclass = n.subsetcls
                                                AND l.subclass = n.subsetscls AND l.setname = n.subsetname
                                 WHERE n.mandt = '100' AND n.setclass = '0102' AND l.valsign = 'I'
                                   AND n.subclass IN (SELECT kokrs FROM tka01 WHERE mandt = '100' AND kokrs = '1000'
                                                      UNION SELECT ktopl FROM tka01 WHERE mandt = '100' AND kokrs = '1000')
                                UNION ALL
                                /* 레벨2 */
                                SELECT n1.setname, l.valfrom, l.valto
                                  FROM setnode n1
                                  JOIN setnode n2 ON n2.mandt = n1.mandt AND n2.setclass = n1.subsetcls
                                                 AND n2.subclass = n1.subsetscls AND n2.setname = n1.subsetname
                                  JOIN setleaf l  ON l.mandt = n2.mandt AND l.setclass = n2.subsetcls
                                                 AND l.subclass = n2.subsetscls AND l.setname = n2.subsetname
                                 WHERE n1.mandt = '100' AND n1.setclass = '0102' AND l.valsign = 'I'
                                   AND n1.subclass IN (SELECT kokrs FROM tka01 WHERE mandt = '100' AND kokrs = '1000'
                                                       UNION SELECT ktopl FROM tka01 WHERE mandt = '100' AND kokrs = '1000')
                               ) sx ON sx.root = src.setnr
                          JOIN cskb b ON b.mandt = '100' AND b.kokrs = '1000'
                                     AND b.kstar >= sx.vfrom
                                     AND b.kstar <= CASE WHEN sx.vto = '' THEN sx.vfrom ELSE sx.vto END
                       ) x
                  JOIN tka01 k      ON k.mandt = '100' AND k.kokrs = '1000'
                  LEFT JOIN tkb9f f ON f.mandt = '100' AND f.ersch = x.ersch
                                   AND f.erzuo = x.erzuo AND f.erkrs = k.erkrs
               ) d
         GROUP BY d.ersch, d.kstar
       ) m ON m.ersch = ts.ersch AND m.kstar = ce.kstar
 WHERE 1 = 1
/* AND ts.ersch = 'FI'      */      /* 특정 전송구조만 */
/* AND m.kstar IS NULL      */      /* 누락만 */
/* AND ce.katyp IN ('11','12') */   /* 매출·매출차감만 */
 ORDER BY ts.ersch, status, priority, ce.kstar;
