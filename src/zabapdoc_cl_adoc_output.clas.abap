CLASS zabapdoc_cl_adoc_output DEFINITION PUBLIC ABSTRACT CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_file,
             name TYPE string,
             mime TYPE string,
             content TYPE xstring,
           END OF ty_file,
           ty_files TYPE STANDARD TABLE OF ty_file WITH DEFAULT KEY,
           BEGIN OF ty_request,
             id TYPE string,
             channel TYPE string,
             destination TYPE string,
             subject TYPE string,
             html TYPE string,
             files TYPE ty_files,
           END OF ty_request,
           BEGIN OF ty_job,
             request TYPE ty_request,
             attempts TYPE i,
             state TYPE string,
             message TYPE string,
           END OF ty_job,
           ty_jobs TYPE STANDARD TABLE OF ty_job WITH DEFAULT KEY.
    METHODS enqueue IMPORTING request TYPE ty_request RETURNING VALUE(accepted) TYPE abap_bool.
    METHODS dispatch IMPORTING retry_failed TYPE abap_bool DEFAULT abap_false.
    METHODS history RETURNING VALUE(result) TYPE ty_jobs.
  PROTECTED SECTION.
    "! Return an empty message only after the destination accepted the request.
    METHODS deliver ABSTRACT IMPORTING request TYPE ty_request RETURNING VALUE(error) TYPE string.
  PRIVATE SECTION.
    DATA jobs TYPE ty_jobs.
    DATA busy TYPE abap_bool.
ENDCLASS.
CLASS zabapdoc_cl_adoc_output IMPLEMENTATION.
  METHOD enqueue.
    DATA temp8 LIKE sy-subrc.
    IF NOT ( busy = abap_true ) AND NOT ( request-id IS INITIAL ) AND NOT ( request-destination IS INITIAL ).
      READ TABLE jobs WITH KEY request-id = request-id TRANSPORTING NO FIELDS.
      temp8 = sy-subrc.
    ENDIF.
    IF busy = abap_true OR request-id IS INITIAL OR request-destination IS INITIAL
       OR temp8 = 0 OR lines( jobs ) >= 1000.
      RETURN.
    ENDIF.
    CASE request-channel.
      WHEN `MAIL` OR `PRINT` OR `DOWNLOAD` OR `STORE`.
      WHEN OTHERS.
        RETURN.
    ENDCASE.
    IF request-files IS INITIAL AND ( request-channel <> `MAIL` OR request-html IS INITIAL ).
      RETURN.
    ENDIF.
    IF request-subject CS |\n| OR request-subject CS |\r| OR request-destination CS |\r| OR request-destination CS |\n|.
      RETURN.
    ENDIF.
    DATA bytes TYPE i.
    bytes = 0.
    DATA file LIKE LINE OF request-files.
    LOOP AT request-files INTO file.
      bytes = bytes + xstrlen( file-content ).
      IF file-name IS INITIAL OR file-name CA |/\\\r\n| OR file-mime IS INITIAL OR file-content IS INITIAL OR bytes > 10485760.
        RETURN.
      ENDIF.
    ENDLOOP.
    DATA temp9 TYPE zabapdoc_cl_adoc_output=>ty_job.
    CLEAR temp9.
    temp9-request = request.
    temp9-state = `QUEUED`.
    INSERT temp9 INTO TABLE jobs.
    accepted = abap_true.
  ENDMETHOD.
  METHOD dispatch.
    IF busy = abap_true.
      RETURN.
    ENDIF.
    busy = abap_true.
    FIELD-SYMBOLS <job> LIKE LINE OF jobs.
    LOOP AT jobs ASSIGNING <job>.
      IF <job>-state <> `QUEUED` AND NOT ( retry_failed = abap_true AND <job>-state = `FAILED` AND <job>-attempts < 3 ).
        CONTINUE.
      ENDIF.
      <job>-attempts = <job>-attempts + 1.
      TRY.
          <job>-message = deliver( <job>-request ).
          DATA failure TYPE REF TO cx_root.
        CATCH cx_root INTO failure.
          <job>-message = failure->get_text( ).
          IF <job>-message IS INITIAL.
            <job>-message = `Adapter exception`.
          ENDIF.
      ENDTRY.
      DATA temp10 TYPE zabapdoc_cl_adoc_output=>ty_job-state.
      IF <job>-message IS INITIAL.
        temp10 = `ACCEPTED`.
      ELSE.
        temp10 = `FAILED`.
      ENDIF.
      <job>-state = temp10.
    ENDLOOP.
    busy = abap_false.
  ENDMETHOD.
  METHOD history.
    result = jobs.
  ENDMETHOD.
ENDCLASS.
