" Body of DELIVER, Standard ABAP only. Validate addresses and allowed destinations first.
" A mail leaves with the next COMMIT WORK of the caller.
CASE request-channel.
  WHEN 'MAIL'.
    DATA(send) = cl_bcs=>create_persistent( ).
    DATA(body) = cl_bcs_convert=>string_to_soli( request-html ).
    DATA(doc) = cl_document_bcs=>create_document( i_type = 'HTM' i_text = body i_subject = CONV #( request-subject ) ).
    LOOP AT request-files INTO DATA(file).
      " the file name in the header: the subject has 50 characters, and the type BIN would become the extension
      doc->add_attachment( i_attachment_type = 'BIN' i_attachment_subject = CONV #( file-name )
        i_attachment_header = VALUE #( ( line = |&SO_FILENAME={ file-name }| ) )
        i_attachment_size = CONV #( xstrlen( file-content ) )
        i_att_content_hex = cl_bcs_convert=>xstring_to_solix( file-content ) ).
    ENDLOOP.
    send->set_document( doc ).
    " the subject of the document is cut after 50 characters, this one is not
    send->set_message_subject( request-subject ).
    send->add_recipient( cl_cam_address_bcs=>create_internet_address( CONV #( request-destination ) ) ).
    IF send->send( ) = abap_false.
      error = 'Mail was not accepted'.
    ENDIF.
  WHEN 'DOWNLOAD'.
    IF lines( request-files ) <> 1.
      error = 'Choose a single attachment'.
      RETURN.
    ENDIF.
    DATA(bytes) = request-files[ 1 ]-content.
    DATA(binary) = cl_bcs_convert=>xstring_to_solix( bytes ).
    cl_gui_frontend_services=>gui_download( EXPORTING filename = request-destination filetype = 'BIN'
      bin_filesize = xstrlen( bytes ) confirm_overwrite = abap_true CHANGING data_tab = binary EXCEPTIONS OTHERS = 1 ).
    IF sy-subrc <> 0.
      error = 'Frontend download failed'.
    ENDIF.
  WHEN 'PRINT'.
    IF lines( request-files ) <> 1 OR request-files[ 1 ]-mime <> 'application/pdf'.
      error = 'Expected one PDF'.
      RETURN.
    ENDIF.
    DATA spool TYPE rspoid.
    CALL FUNCTION 'ADS_CREATE_PDF_SPOOLJOB'
      EXPORTING pdf_data = request-files[ 1 ]-content printer = CONV rspopname( request-destination )
        copies = 1 name = 'ADOC' suffix1 = 'PDF' suffix2 = 'OUT' immediate_print = space auto_delete = space
      IMPORTING spoolid = spool EXCEPTIONS OTHERS = 1.
    IF sy-subrc <> 0 OR spool IS INITIAL.
      error = 'Spool creation failed'.
    ENDIF.
  WHEN OTHERS.
    error = 'Use an application-owned storage adapter for STORE'.
ENDCASE.
