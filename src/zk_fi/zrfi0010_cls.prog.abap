*&---------------------------------------------------------------------*
*& Include          ZRFI0010_CLS
*&---------------------------------------------------------------------*
*&---------------------------------------------------------------------*
*& Class (Definition) lcl_event_receiver
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
CLASS lcl_event_receiver DEFINITION.
  PUBLIC SECTION.
    METHODS handle_hotspot_click
      FOR EVENT hotspot_click OF cl_gui_alv_grid
      IMPORTING e_row_id e_column_id es_row_no.
ENDCLASS.
*&---------------------------------------------------------------------*
*& Class (Implementation) lcl_event_receiver
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
CLASS lcl_event_receiver IMPLEMENTATION.
  METHOD handle_hotspot_click.
    PERFORM alv_cl_hotspot_click using e_row_id e_column_id es_row_no.
  ENDMETHOD.
ENDCLASS.

DATA: GO_EVENT_RECEIVER TYPE REF TO lcl_event_receiver.
