CLASS zabapdoc_cl_adoc_output DEFINITION PUBLIC ABSTRACT CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_recipient,
             id      TYPE string,
             address TYPE string,
           END OF ty_recipient,
           ty_recipients TYPE STANDARD TABLE OF ty_recipient WITH DEFAULT KEY.
    TYPES: BEGIN OF ty_file,
             name    TYPE string,
             mime    TYPE string,
             content TYPE xstring,
           END OF ty_file,
           ty_files TYPE STANDARD TABLE OF ty_file WITH DEFAULT KEY,
           BEGIN OF ty_request,
             id          TYPE string,
             channel     TYPE string,
             destination TYPE string,
             subject     TYPE string,
             html        TYPE string,
             files       TYPE ty_files,
           END OF ty_request,
           BEGIN OF ty_job,
             request  TYPE ty_request,
             attempts TYPE i,
             state    TYPE string,
             message  TYPE string,
           END OF ty_job,
           ty_jobs TYPE STANDARD TABLE OF ty_job WITH DEFAULT KEY.
    "! Queue one mail per recipient. The ID and the destination come from the recipient.
    "! If one recipient is refused, none is queued.
    METHODS mail_batch
      IMPORTING
        request         TYPE ty_request
        recipients      TYPE ty_recipients
      RETURNING
        VALUE(accepted) TYPE abap_bool.
    "! Load a snapshot of the history into an empty queue. An inconsistent snapshot is refused as a whole.
    METHODS restore IMPORTING snapshot TYPE ty_jobs RETURNING VALUE(accepted) TYPE abap_bool.
    "! Record the receipt of an accepted job, which is then delivered.
    METHODS confirm
      IMPORTING
        id              TYPE string
        receipt         TYPE string
      RETURNING
        VALUE(accepted) TYPE abap_bool.
    "! Queue one request. A request that is incomplete, too large or already known by its ID is refused.
    "! A mail has one address; whether a destination exists and is allowed is for the caller to check.
    METHODS enqueue IMPORTING request TYPE ty_request RETURNING VALUE(accepted) TYPE abap_bool.
    "! Hand every queued job to the destination, on request also the failed ones, up to three attempts per job.
    METHODS dispatch IMPORTING retry_failed TYPE abap_bool DEFAULT abap_false.
    "! Return all jobs with state, attempts and message. The result includes the attachments.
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
    DATA temp73 LIKE sy-subrc.
    IF NOT ( busy = abap_true ) AND NOT ( request-id IS INITIAL ) AND NOT ( request-destination IS INITIAL ).
      READ TABLE jobs WITH KEY request-id = request-id TRANSPORTING NO FIELDS.
      temp73 = sy-subrc.
    ENDIF.
    IF busy = abap_true OR request-id IS INITIAL OR request-destination IS INITIAL
        OR temp73 = 0 OR lines( jobs ) >= 1000.
      RETURN.
    ENDIF.
    IF request-channel <> `MAIL` AND request-channel <> `PRINT`
        AND request-channel <> `DOWNLOAD` AND request-channel <> `STORE`.
      RETURN.
    ENDIF.
    IF request-files IS INITIAL AND ( request-channel <> `MAIL` OR request-html IS INITIAL ).
      RETURN.
    ENDIF.
    IF request-subject CS |\n| OR request-subject CS |\r| OR request-destination CS |\r| OR request-destination CS |\n|
        OR request-id CA |\r\n|.
      RETURN.
    ENDIF.
    " several addresses in one job: neither its state nor a receipt could tell them apart
    IF request-channel = `MAIL` AND request-destination CS `@` AND request-destination CA `,; `.
      RETURN.
    ENDIF.
    DATA bytes TYPE i.
    bytes = 0.
    DATA file LIKE LINE OF request-files.
    LOOP AT request-files INTO file.
      bytes = bytes + xstrlen( file-content ).
      IF file-name IS INITIAL OR file-name = `.` OR file-name = `..` OR file-name CA |/\\\r\n|
          OR file-mime IS INITIAL OR file-mime CA |\r\n|
          OR file-content IS INITIAL OR bytes > 10485760.
        RETURN.
      ENDIF.
    ENDLOOP.
    DATA temp74 TYPE zabapdoc_cl_adoc_output=>ty_job.
    CLEAR temp74.
    temp74-request = request.
    temp74-state = `QUEUED`.
    INSERT temp74 INTO TABLE jobs.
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
      DATA temp75 TYPE zabapdoc_cl_adoc_output=>ty_job-state.
      IF <job>-message IS INITIAL.
        temp75 = `ACCEPTED`.
      ELSE.
        temp75 = `FAILED`.
      ENDIF.
      <job>-state = temp75.
    ENDLOOP.
    busy = abap_false.
  ENDMETHOD.

  METHOD history.
    result = jobs.
  ENDMETHOD.

  METHOD mail_batch.
    IF busy = abap_true OR recipients IS INITIAL OR request-channel <> `MAIL`.
      RETURN.
    ENDIF.
    DATA before LIKE jobs.
    before = jobs.
    DATA recipient LIKE LINE OF recipients.
    LOOP AT recipients INTO recipient.
      DATA copy LIKE request.
      copy = request.
      copy-id = recipient-id.
      copy-destination = recipient-address.
      IF recipient-address NS `@` OR recipient-address CA `,; ` OR enqueue( copy ) = abap_false.
        jobs = before.
        RETURN.
      ENDIF.
    ENDLOOP.
    accepted = abap_true.
  ENDMETHOD.

  METHOD restore.
    IF busy = abap_true OR jobs IS NOT INITIAL.
      RETURN.
    ENDIF.
    DATA job LIKE LINE OF snapshot.
    LOOP AT snapshot INTO job.
      IF job-attempts < 0 OR job-attempts > 3
          OR ( job-state = `QUEUED` AND job-attempts <> 0 )
          OR ( job-state <> `QUEUED` AND job-attempts = 0 )
          OR ( ( job-state = `DELIVERED` OR job-state = `FAILED` ) AND job-message IS INITIAL )
          OR ( ( job-state = `QUEUED` OR job-state = `ACCEPTED` ) AND job-message IS NOT INITIAL )
          OR ( job-state <> `QUEUED` AND job-state <> `ACCEPTED` AND job-state <> `FAILED`
           AND job-state <> `DELIVERED` )
          OR enqueue( job-request ) = abap_false.
        CLEAR jobs.
        RETURN.
      ENDIF.
    ENDLOOP.
    jobs = snapshot.
    accepted = abap_true.
  ENDMETHOD.

  METHOD confirm.
    IF busy = abap_true OR receipt IS INITIAL.
      RETURN.
    ENDIF.
    FIELD-SYMBOLS <job> LIKE LINE OF jobs.
    LOOP AT jobs ASSIGNING <job> WHERE state = `ACCEPTED`.
      IF <job>-request-id = id.
        <job>-state = `DELIVERED`.
        <job>-message = receipt.
        accepted = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
