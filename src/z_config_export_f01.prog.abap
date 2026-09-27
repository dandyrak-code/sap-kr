*&---------------------------------------------------------------------*
*& Include          Z_CONFIG_EXPORT_F01
*&---------------------------------------------------------------------*
CLASS lcl_csv IMPLEMENTATION.
  METHOD esc.
    rv_val = |{ iv_val }|.
    IF rv_val CA |",\r\n|.
      REPLACE ALL OCCURRENCES OF `"` IN rv_val WITH `""`.
      rv_val = |"{ rv_val }"|.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

*&---------------------------------------------------------------------*
*& Form F_INIT
*&---------------------------------------------------------------------*
FORM f_init.
  s_comp[] = VALUE #( sign = 'I' option = 'CP'
                      ( low = 'FI*' ) ( low = 'CO*' ) ( low = 'SD*' )
                      ( low = 'MM*' ) ( low = 'PP*' ) ).
  s_class[] = VALUE #( sign = 'I' option = 'EQ' ( low = 'C' ) ( low = 'G' ) ).
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_F4_PCDIR
*&---------------------------------------------------------------------*
FORM f_f4_pcdir.
  DATA lv_folder TYPE string.

  cl_gui_frontend_services=>directory_browse(
    CHANGING
      selected_folder = lv_folder
    EXCEPTIONS
      OTHERS          = 1 ).
  IF sy-subrc = 0 AND lv_folder IS NOT INITIAL.
    p_pcdir = lv_folder.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_CHECK_SCREEN
*&---------------------------------------------------------------------*
FORM f_check_screen.
  IF p_maxrow < 0.
    MESSAGE '테이블당 최대 건수는 0 이상이어야 합니다(0 = 무제한)' TYPE 'E'.
  ENDIF.
  IF p_zipn <= 0.
    MESSAGE 'ZIP당 최대 테이블 수는 1 이상이어야 합니다' TYPE 'E'.
  ENDIF.
  IF p_mexp = abap_true AND p_pc = abap_true AND p_pcdir IS INITIAL.
    MESSAGE 'PC 저장 폴더를 입력하세요' TYPE 'E'.
  ENDIF.
  IF p_mexp = abap_true AND p_srv = abap_true AND p_srvdir IS INITIAL.
    MESSAGE '서버 저장 경로를 입력하세요(AL11에서 확인)' TYPE 'E'.
  ENDIF.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_COLLECT_TABLES  (컴포넌트·납품클래스·테이블명으로 후보 수집)
*&---------------------------------------------------------------------*
FORM f_collect_tables.
  TYPES: BEGIN OF ty_cand,
           tabname  TYPE dd02l-tabname,
           contflag TYPE dd02l-contflag,
           clidep   TYPE dd02l-clidep,
           devclass TYPE tadir-devclass,
           ps_posid TYPE df14l-ps_posid,
         END OF ty_cand.

  DATA lt_cand TYPE STANDARD TABLE OF ty_cand.

  " 조건이 하나도 없으면 전체 DDIC(수십만 개)를 읽게 되므로 추가 테이블만 처리
  IF s_comp[] IS NOT INITIAL OR s_class[] IS NOT INITIAL OR s_tabnm[] IS NOT INITIAL.
    SELECT DISTINCT d~tabname, d~contflag, d~clidep, t~devclass, c~ps_posid
      FROM dd02l AS d
      INNER JOIN tadir AS t ON  t~pgmid    = 'R3TR'
                            AND t~object   = 'TABL'
                            AND t~obj_name = d~tabname
      INNER JOIN tdevc AS p ON p~devclass = t~devclass
      LEFT OUTER JOIN df14l AS c ON  c~fctr_id  = p~component
                                 AND c~as4local = 'A'
      WHERE d~as4local = 'A'
        AND d~as4vers  = '0000'
        AND d~tabclass = 'TRANSP'
        AND d~contflag IN @s_class
        AND d~tabname  IN @s_tabnm
        AND c~ps_posid IN @s_comp
      INTO TABLE @lt_cand.
  ENDIF.

  " 한 패키지 컴포넌트가 여러 버전으로 조인되면 테이블이 중복되므로 테이블 단위로 정리
  SORT lt_cand BY tabname.
  DELETE ADJACENT DUPLICATES FROM lt_cand COMPARING tabname.

  gt_table = VALUE #( FOR ls_cand IN lt_cand
                      ( tabname  = ls_cand-tabname
                        contflag = ls_cand-contflag
                        clidep   = ls_cand-clidep
                        devclass = ls_cand-devclass
                        ps_posid = ls_cand-ps_posid
                        origin   = 'AUTO' ) ).

  " 코드만 있는 설정은 이해가 어려우므로 텍스트 테이블(외래키 유형 TEXT)도 같이 추출
  IF p_text = abap_true AND gt_table IS NOT INITIAL.
    SELECT DISTINCT tabname
      FROM dd08l
      FOR ALL ENTRIES IN @gt_table
      WHERE checktable = @gt_table-tabname
        AND frkart     = 'TEXT'
        AND as4local   = 'A'
      INTO TABLE @DATA(lt_text).
    LOOP AT lt_text INTO DATA(ls_text).
      PERFORM f_add_table USING ls_text-tabname 'TEXT'.
    ENDLOOP.
  ENDIF.

  LOOP AT s_addtb INTO DATA(ls_add).
    PERFORM f_add_table USING ls_add-low 'MANUAL'.
  ENDLOOP.

  IF gt_table IS INITIAL.
    MESSAGE '조건에 맞는 테이블이 없습니다' TYPE 'S' DISPLAY LIKE 'E'.
    LEAVE LIST-PROCESSING.
  ENDIF.

  SORT gt_table BY tabname.
  PERFORM f_read_texts.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_ADD_TABLE  (텍스트 테이블·직접 입력 테이블 추가)
*&---------------------------------------------------------------------*
FORM f_add_table USING pv_tab    TYPE dd02l-tabname
                       pv_origin TYPE csequence.
  CHECK pv_tab IS NOT INITIAL.
  CHECK NOT line_exists( gt_table[ tabname = pv_tab ] ).

  SELECT SINGLE d~tabname, d~contflag, d~clidep, t~devclass, c~ps_posid
    FROM dd02l AS d
    LEFT OUTER JOIN tadir AS t ON  t~pgmid    = 'R3TR'
                               AND t~object   = 'TABL'
                               AND t~obj_name = d~tabname
    LEFT OUTER JOIN tdevc AS p ON p~devclass = t~devclass
    LEFT OUTER JOIN df14l AS c ON  c~fctr_id  = p~component
                               AND c~as4local = 'A'
    WHERE d~tabname  = @pv_tab
      AND d~as4local = 'A'
      AND d~as4vers  = '0000'
      AND d~tabclass = 'TRANSP'
    INTO @DATA(ls_dd).
  IF sy-subrc <> 0.
    APPEND VALUE #( tabname = pv_tab
                    origin  = pv_origin
                    status  = 'SKIP'
                    message = '활성 투명 테이블이 아님' ) TO gt_table.
    RETURN.
  ENDIF.

  APPEND VALUE #( tabname  = ls_dd-tabname
                  contflag = ls_dd-contflag
                  clidep   = ls_dd-clidep
                  devclass = ls_dd-devclass
                  ps_posid = ls_dd-ps_posid
                  origin   = pv_origin ) TO gt_table.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_READ_TEXTS  (테이블 설명 한국어/영어)
*&---------------------------------------------------------------------*
FORM f_read_texts.
  SELECT tabname, ddlanguage, ddtext
    FROM dd02t
    FOR ALL ENTRIES IN @gt_table
    WHERE tabname  = @gt_table-tabname
      AND as4local = 'A'
      AND as4vers  = '0000'
      AND ( ddlanguage = @c_lang_ko OR ddlanguage = @c_lang_en )
    INTO TABLE @DATA(lt_txt).
  SORT lt_txt BY tabname ddlanguage.

  LOOP AT gt_table ASSIGNING FIELD-SYMBOL(<fs_tab>).
    READ TABLE lt_txt INTO DATA(ls_txt)
      WITH KEY tabname = <fs_tab>-tabname ddlanguage = c_lang_ko BINARY SEARCH.
    IF sy-subrc = 0.
      <fs_tab>-text_ko = ls_txt-ddtext.
    ENDIF.
    READ TABLE lt_txt INTO ls_txt
      WITH KEY tabname = <fs_tab>-tabname ddlanguage = c_lang_en BINARY SEARCH.
    IF sy-subrc = 0.
      <fs_tab>-text_en = ls_txt-ddtext.
    ENDIF.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_COUNT_ROWS  (목록 조회 시 건수)
*&---------------------------------------------------------------------*
FORM f_count_rows.
  DATA: lv_idx   TYPE i,
        lv_total TYPE i.

  lv_total = lines( gt_table ).
  LOOP AT gt_table ASSIGNING FIELD-SYMBOL(<fs_tab>) WHERE status IS INITIAL.
    lv_idx = sy-tabix.
    PERFORM f_progress USING lv_idx lv_total <fs_tab>-tabname.
    TRY.
        SELECT COUNT(*) FROM (<fs_tab>-tabname) INTO @<fs_tab>-rows_tot.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_db INTO DATA(lx_err).
        <fs_tab>-status  = 'ERROR'.
        <fs_tab>-message = lx_err->get_text( ).
    ENDTRY.
  ENDLOOP.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_PROGRESS
*&---------------------------------------------------------------------*
FORM f_progress USING pv_idx   TYPE i
                      pv_total TYPE i
                      pv_tab   TYPE csequence.
  CHECK sy-batch IS INITIAL.
  cl_progress_indicator=>progress_indicate(
    i_text               = |{ pv_idx }/{ pv_total } { pv_tab }|
    i_processed          = pv_idx
    i_total              = pv_total
    i_output_immediately = abap_false ).
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_EXPORT  (테이블별 CSV → ZIP, ZIP당 테이블 수로 분할)
*&---------------------------------------------------------------------*
FORM f_export.
  DATA: lv_idx   TYPE i,
        lv_total TYPE i.

  IF sy-batch = abap_true AND p_pc = abap_true.
    MESSAGE 'PC 다운로드는 백그라운드에서 실행할 수 없습니다. 서버 저장을 선택하세요' TYPE 'E'.
  ENDIF.

  GET TIME STAMP FIELD gv_start.
  gv_base = |CONFIG_{ sy-sysid }_{ sy-mandt }_{ sy-datum }_{ sy-uzeit }|.
  go_zip  = NEW #( ).

  gt_field_csv = VALUE #( ( `TABNAME,POSITION,FIELDNAME,KEY,DATATYPE,LENGTH,DECIMALS,DATA_ELEMENT,CHECKTABLE,REFTABLE,REFFIELD,TEXT_KO,TEXT_EN` ) ).
  gt_rel_csv   = VALUE #( ( `TABNAME,FIELDNAME,CHECKTABLE,FK_TYPE,CARD,CARDLEFT` ) ).

  lv_total = lines( gt_table ).
  LOOP AT gt_table ASSIGNING FIELD-SYMBOL(<fs_tab>).
    lv_idx = sy-tabix.
    CHECK <fs_tab>-status IS INITIAL.

    PERFORM f_progress USING lv_idx lv_total <fs_tab>-tabname.
    PERFORM f_export_table CHANGING <fs_tab>.

    IF gv_zip_files >= p_zipn.
      PERFORM f_flush_zip.
    ENDIF.
  ENDLOOP.

  PERFORM f_add_catalogs.
  PERFORM f_flush_zip.

  MESSAGE |ZIP { lines( gt_files ) }개 저장 완료. 첫 파일: { VALUE #( gt_files[ 1 ] OPTIONAL ) }| TYPE 'S'.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_EXPORT_TABLE  (한 테이블: 권한 → 필드정보 → 데이터 → CSV)
*&---------------------------------------------------------------------*
FORM f_export_table CHANGING ps_tab TYPE ty_table.
  DATA: lr_data  TYPE REF TO data,
        lt_df_ko TYPE STANDARD TABLE OF dfies,
        lt_df_en TYPE STANDARD TABLE OF dfies,
        lt_lines TYPE string_table,
        lt_vals  TYPE string_table,
        lv_tabnm TYPE ddobjname,
        lv_fname TYPE string,
        lv_csv   TYPE string.

  FIELD-SYMBOLS: <lt_data> TYPE STANDARD TABLE,
                 <ls_row>  TYPE any,
                 <lv_fld>  TYPE any.

  " 표준 테이블 조회 권한(S_TABU_DIS / S_TABU_NAM)
  CALL FUNCTION 'VIEW_AUTHORITY_CHECK'
    EXPORTING
      view_action                    = 'S'
      view_name                      = ps_tab-tabname
      no_warning_for_clientindep     = 'X'
    EXCEPTIONS
      invalid_action                 = 1
      no_authority                   = 2
      no_clientindependent_authority = 3
      table_not_found                = 4
      no_linedependent_authority     = 5
      OTHERS                         = 6.
  IF sy-subrc <> 0.
    ps_tab-status  = 'NO_AUTH'.
    ps_tab-message = |조회 권한 없음(VIEW_AUTHORITY_CHECK rc={ sy-subrc })|.
    RETURN.
  ENDIF.

  lv_tabnm = ps_tab-tabname.
  CALL FUNCTION 'DDIF_FIELDINFO_GET'
    EXPORTING
      tabname   = lv_tabnm
      langu     = c_lang_ko
    TABLES
      dfies_tab = lt_df_ko
    EXCEPTIONS
      OTHERS    = 1.
  IF sy-subrc <> 0 OR lt_df_ko IS INITIAL.
    ps_tab-status  = 'ERROR'.
    ps_tab-message = '필드 정보를 읽지 못함'.
    RETURN.
  ENDIF.

  CALL FUNCTION 'DDIF_FIELDINFO_GET'
    EXPORTING
      tabname   = lv_tabnm
      langu     = c_lang_en
    TABLES
      dfies_tab = lt_df_en
    EXCEPTIONS
      OTHERS    = 1.

  TRY.
      CREATE DATA lr_data TYPE STANDARD TABLE OF (ps_tab-tabname).
      ASSIGN lr_data->* TO <lt_data>.

      SELECT COUNT(*) FROM (ps_tab-tabname) INTO @ps_tab-rows_tot.

      " 키 순서로 읽어야 날짜별로 다시 추출했을 때 파일끼리 비교가 됨
      SELECT FROM (ps_tab-tabname)
        FIELDS *
        ORDER BY PRIMARY KEY
        INTO TABLE @<lt_data>
        UP TO @p_maxrow ROWS.
    CATCH cx_sy_create_data_error cx_sy_dynamic_osql_error cx_sy_open_sql_db INTO DATA(lx_err).
      ps_tab-status  = 'ERROR'.
      ps_tab-message = lx_err->get_text( ).
      RETURN.
  ENDTRY.

  " 필드 정보
  LOOP AT lt_df_ko INTO DATA(ls_df).
    DATA(ls_df_en) = VALUE dfies( ).
    READ TABLE lt_df_en INTO ls_df_en WITH KEY fieldname = ls_df-fieldname.
    APPEND concat_lines_of( sep = `,` table = VALUE string_table(
      ( lcl_csv=>esc( ps_tab-tabname ) )
      ( lcl_csv=>esc( ls_df-position ) )
      ( lcl_csv=>esc( ls_df-fieldname ) )
      ( lcl_csv=>esc( ls_df-keyflag ) )
      ( lcl_csv=>esc( ls_df-datatype ) )
      ( lcl_csv=>esc( ls_df-leng ) )
      ( lcl_csv=>esc( ls_df-decimals ) )
      ( lcl_csv=>esc( ls_df-rollname ) )
      ( lcl_csv=>esc( ls_df-checktable ) )
      ( lcl_csv=>esc( ls_df-reftable ) )
      ( lcl_csv=>esc( ls_df-reffield ) )
      ( lcl_csv=>esc( ls_df-fieldtext ) )
      ( lcl_csv=>esc( ls_df_en-fieldtext ) ) ) ) TO gt_field_csv.
  ENDLOOP.

  " 외래키 관계
  SELECT fieldname, checktable, frkart, card, cardleft
    FROM dd08l
    WHERE tabname  = @ps_tab-tabname
      AND as4local = 'A'
      AND as4vers  = '0000'
    INTO TABLE @DATA(lt_fk).
  LOOP AT lt_fk INTO DATA(ls_fk).
    APPEND |{ ps_tab-tabname },{ ls_fk-fieldname },{ ls_fk-checktable },{ ls_fk-frkart },{ ls_fk-card },{ ls_fk-cardleft }| TO gt_rel_csv.
  ENDLOOP.

  " 데이터 CSV: 1행 = 기술 필드명, 값은 DB 저장값 그대로(앞자리 0 유지)
  APPEND concat_lines_of( sep = `,` table = VALUE string_table( FOR ls_h IN lt_df_ko ( CONV string( ls_h-fieldname ) ) ) ) TO lt_lines.

  LOOP AT <lt_data> ASSIGNING <ls_row>.
    CLEAR lt_vals.
    DO.
      ASSIGN COMPONENT sy-index OF STRUCTURE <ls_row> TO <lv_fld>.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      APPEND lcl_csv=>esc( <lv_fld> ) TO lt_vals.
    ENDDO.
    APPEND concat_lines_of( table = lt_vals sep = `,` ) TO lt_lines.
  ENDLOOP.

  ps_tab-rows_exp = lines( <lt_data> ).
  ps_tab-status   = COND #( WHEN ps_tab-rows_tot = 0                THEN 'EMPTY'
                            WHEN ps_tab-rows_exp < ps_tab-rows_tot  THEN 'TRUNCATED'
                            ELSE                                         'OK' ).
  FREE <lt_data>.

  lv_csv   = concat_lines_of( table = lt_lines sep = |\r\n| ).
  lv_fname = |{ ps_tab-tabname }.csv|.
  REPLACE ALL OCCURRENCES OF `/` IN lv_fname WITH `#`.   " 네임스페이스 테이블(/XXX/...)
  PERFORM f_zip_add USING lv_fname lv_csv.
  gv_zip_files = gv_zip_files + 1.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_ZIP_ADD  (UTF-8 + BOM: 엑셀에서 한글이 깨지지 않게)
*&---------------------------------------------------------------------*
FORM f_zip_add USING pv_name TYPE string
                     pv_csv  TYPE string.
  DATA lv_x TYPE xstring.

  lv_x = cl_abap_codepage=>convert_to( source = pv_csv codepage = `UTF-8` ).
  CONCATENATE cl_abap_char_utilities=>byte_order_mark_utf8 lv_x INTO lv_x IN BYTE MODE.
  go_zip->add( name = pv_name content = lv_x ).
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_ADD_CATALOGS  (TABLE_LIST / FIELD_INFO / TABLE_RELATIONS / EXPORT_LOG)
*&---------------------------------------------------------------------*
FORM f_add_catalogs.
  DATA: lt_lines TYPE string_table,
        lv_csv   TYPE string,
        lv_end   TYPE timestampl.

  lt_lines = VALUE #( ( `TABNAME,TEXT_KO,TEXT_EN,DELIVERY_CLASS,CLIENT_DEPENDENT,PACKAGE,COMPONENT,ORIGIN,ROWS_TOTAL,ROWS_EXPORTED,STATUS,MESSAGE` ) ).
  LOOP AT gt_table INTO DATA(ls_tab).
    APPEND concat_lines_of( sep = `,` table = VALUE string_table(
      ( lcl_csv=>esc( ls_tab-tabname ) )
      ( lcl_csv=>esc( ls_tab-text_ko ) )
      ( lcl_csv=>esc( ls_tab-text_en ) )
      ( lcl_csv=>esc( ls_tab-contflag ) )
      ( lcl_csv=>esc( ls_tab-clidep ) )
      ( lcl_csv=>esc( ls_tab-devclass ) )
      ( lcl_csv=>esc( ls_tab-ps_posid ) )
      ( lcl_csv=>esc( ls_tab-origin ) )
      ( lcl_csv=>esc( ls_tab-rows_tot ) )
      ( lcl_csv=>esc( ls_tab-rows_exp ) )
      ( lcl_csv=>esc( ls_tab-status ) )
      ( lcl_csv=>esc( ls_tab-message ) ) ) ) TO lt_lines.
  ENDLOOP.
  lv_csv = concat_lines_of( table = lt_lines sep = |\r\n| ).
  PERFORM f_zip_add USING `TABLE_LIST.csv` lv_csv.

  lv_csv = concat_lines_of( table = gt_field_csv sep = |\r\n| ).
  PERFORM f_zip_add USING `FIELD_INFO.csv` lv_csv.

  lv_csv = concat_lines_of( table = gt_rel_csv sep = |\r\n| ).
  PERFORM f_zip_add USING `TABLE_RELATIONS.csv` lv_csv.

  GET TIME STAMP FIELD lv_end.
  lt_lines = VALUE #(
    ( `ITEM,VALUE` )
    ( |SYSTEM,{ sy-sysid }| )
    ( |CLIENT,{ sy-mandt }| )
    ( |RELEASE,{ sy-saprl }| )
    ( |USER,{ sy-uname }| )
    ( |START_UTC,{ gv_start TIMESTAMP = ISO }| )
    ( |END_UTC,{ lv_end TIMESTAMP = ISO }| )
    ( |COMPONENTS,{ lcl_csv=>esc( REDUCE string( INIT s = `` FOR rc IN s_comp[]  NEXT s = s && rc-sign && rc-option && rc-low && ` ` ) ) }| )
    ( |DELIVERY_CLASSES,{ lcl_csv=>esc( REDUCE string( INIT s = `` FOR rk IN s_class[] NEXT s = s && rk-low && ` ` ) ) }| )
    ( |MAX_ROWS_PER_TABLE,{ p_maxrow }| )
    ( |TABLES_TOTAL,{ lines( gt_table ) }| )
    ( |OK,{ REDUCE i( INIT n = 0 FOR t IN gt_table WHERE ( status = 'OK' ) NEXT n = n + 1 ) }| )
    ( |EMPTY,{ REDUCE i( INIT n = 0 FOR t IN gt_table WHERE ( status = 'EMPTY' ) NEXT n = n + 1 ) }| )
    ( |TRUNCATED,{ REDUCE i( INIT n = 0 FOR t IN gt_table WHERE ( status = 'TRUNCATED' ) NEXT n = n + 1 ) }| )
    ( |NO_AUTH,{ REDUCE i( INIT n = 0 FOR t IN gt_table WHERE ( status = 'NO_AUTH' ) NEXT n = n + 1 ) }| )
    ( |ERROR,{ REDUCE i( INIT n = 0 FOR t IN gt_table WHERE ( status = 'ERROR' ) NEXT n = n + 1 ) }| )
    ( |SKIP,{ REDUCE i( INIT n = 0 FOR t IN gt_table WHERE ( status = 'SKIP' ) NEXT n = n + 1 ) }| ) ).
  lv_csv = concat_lines_of( table = lt_lines sep = |\r\n| ).
  PERFORM f_zip_add USING `EXPORT_LOG.csv` lv_csv.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_FLUSH_ZIP  (현재 ZIP을 파일로 쓰고 새 ZIP 시작)
*&---------------------------------------------------------------------*
FORM f_flush_zip.
  DATA: lv_name TYPE string,
        lv_x    TYPE xstring.

  CHECK go_zip IS BOUND AND go_zip->files IS NOT INITIAL.

  gv_part = gv_part + 1.
  lv_name = |{ gv_base }_{ gv_part WIDTH = 3 ALIGN = RIGHT PAD = '0' }.zip|.
  lv_x    = go_zip->save( ).
  PERFORM f_write_file USING lv_name lv_x.

  go_zip = NEW #( ).
  CLEAR gv_zip_files.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_WRITE_FILE  (PC 다운로드 또는 서버 저장)
*&---------------------------------------------------------------------*
FORM f_write_file USING pv_name TYPE string
                        pv_x    TYPE xstring.
  DATA: lv_path TYPE string,
        lv_len  TYPE i,
        lv_msg  TYPE string,
        lt_bin  TYPE solix_tab.

  IF p_pc = abap_true.
    lv_path = p_pcdir.
    IF lv_path IS NOT INITIAL AND substring( val = lv_path off = strlen( lv_path ) - 1 len = 1 ) <> `\`.
      lv_path = lv_path && `\`.
    ENDIF.
    lv_path = lv_path && pv_name.
    lt_bin  = cl_bcs_convert=>xstring_to_solix( pv_x ).
    lv_len  = xstrlen( pv_x ).

    cl_gui_frontend_services=>gui_download(
      EXPORTING
        bin_filesize = lv_len
        filename     = lv_path
        filetype     = 'BIN'
      CHANGING
        data_tab     = lt_bin
      EXCEPTIONS
        OTHERS       = 1 ).
    IF sy-subrc <> 0.
      MESSAGE |{ lv_path } 저장 실패| TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
  ELSE.
    lv_path = p_srvdir.
    IF lv_path IS NOT INITIAL AND substring( val = lv_path off = strlen( lv_path ) - 1 len = 1 ) <> `/`.
      lv_path = lv_path && `/`.
    ENDIF.
    lv_path = lv_path && pv_name.

    " OPEN DATASET이 S_DATASET 권한을 직접 검사한다
    TRY.
        OPEN DATASET lv_path FOR OUTPUT IN BINARY MODE.
        IF sy-subrc <> 0.
          MESSAGE |{ lv_path } 파일을 열 수 없습니다| TYPE 'S' DISPLAY LIKE 'E'.
          RETURN.
        ENDIF.
        TRANSFER pv_x TO lv_path.
        CLOSE DATASET lv_path.
      CATCH cx_sy_file_open cx_sy_file_authority cx_sy_file_io cx_sy_file_open_mode INTO DATA(lx_file).
        lv_msg = lx_file->get_text( ).
        MESSAGE lv_msg TYPE 'S' DISPLAY LIKE 'E'.
        RETURN.
    ENDTRY.
  ENDIF.

  APPEND lv_path TO gt_files.
ENDFORM.

*&---------------------------------------------------------------------*
*& Form F_SHOW_LIST  (대상 목록 / 추출 결과)
*&---------------------------------------------------------------------*
FORM f_show_list.
  DATA: lo_alv  TYPE REF TO cl_salv_table,
        lo_cols TYPE REF TO cl_salv_columns_table.

  CHECK gt_table IS NOT INITIAL.

  TRY.
      cl_salv_table=>factory(
        IMPORTING r_salv_table = lo_alv
        CHANGING  t_table      = gt_table ).
    CATCH cx_salv_msg.
      RETURN.
  ENDTRY.

  lo_alv->get_functions( )->set_all( abap_true ).
  lo_alv->get_display_settings( )->set_striped_pattern( abap_true ).
  lo_alv->get_display_settings( )->set_list_header(
    COND #( WHEN p_mexp = abap_true THEN |설정 테이블 추출 결과 ({ lines( gt_table ) }개)|
            ELSE                         |설정 테이블 대상 목록 ({ lines( gt_table ) }개)| ) ).

  lo_cols = lo_alv->get_columns( ).
  lo_cols->set_optimize( abap_true ).

  TRY.
      lo_cols->get_column( 'TEXT_KO'  )->set_medium_text( '설명(한국어)' ).
      lo_cols->get_column( 'TEXT_EN'  )->set_medium_text( '설명(영어)' ).
      lo_cols->get_column( 'CONTFLAG' )->set_medium_text( '납품클래스' ).
      lo_cols->get_column( 'CLIDEP'   )->set_medium_text( '클라이언트종속' ).
      lo_cols->get_column( 'DEVCLASS' )->set_medium_text( '패키지' ).
      lo_cols->get_column( 'PS_POSID' )->set_medium_text( '컴포넌트' ).
      lo_cols->get_column( 'ORIGIN'   )->set_medium_text( '포함경로' ).
      lo_cols->get_column( 'ROWS_TOT' )->set_medium_text( '전체건수' ).
      lo_cols->get_column( 'ROWS_EXP' )->set_medium_text( '추출건수' ).
      lo_cols->get_column( 'STATUS'   )->set_medium_text( '상태' ).
      lo_cols->get_column( 'MESSAGE'  )->set_medium_text( '메시지' ).
    CATCH cx_salv_not_found.
  ENDTRY.

  lo_alv->display( ).
ENDFORM.
