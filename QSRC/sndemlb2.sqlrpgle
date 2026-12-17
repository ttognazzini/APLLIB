**free
// SNDEMLB2 - Configure Send Email.  The program behind command SNDEMLCFG,
//            and its prompt override program too.
//
// Called with one parameter (BACKEND), it saves the choice: data area
// SNDEMLPGM, in this program's library, gets the back-end program's name
// (created if it isn't there).  It checks that the back-end program is in
// that library and that the mail product is installed, and warns if the
// product isn't, since an email sent then would fail.
//
// Called with three, as the prompt override program, it returns
// BACKEND(<current choice>), so the prompt shows what is set now.
//
// 2026-12-10  New.  Ticket 4403.
// 2026-12-16  Runs with APLLIB off the library list: the APIs and QCPFMSG are named in QSYS.
ctl-opt main(Main) dftactgrp(*no) actgrp(*caller) bnddir('QSYS/QC2LE')
        option(*srcstmt : *nodebugio);

// Options are here, not on the compile command: it is a plain PDM option 14
exec sql set option commit = *none;

/copy QSRC,SNDEMLCP

dcl-c SETTING 'SNDEMLPGM';

dcl-pr access int(10) extproc('access');
  path pointer value options(*string);
  mode int(10) value;
end-pr;
dcl-c X_OK 1;

dcl-ds ApiError qualified;
  bytesProvided int(10) inz(0);
  bytesAvailable int(10) inz(0);
end-ds;
dcl-pr SendProgramMessage extpgm('QSYS/QMHSNDPM');
  messageId char(7) const;
  messageFile char(20) const;
  messageData char(512) const;
  dataLength int(10) const;
  messageType char(10) const;
  callStackEntry char(10) const;
  callStackCounter int(10) const;
  messageKey char(4);
  errorCode likeds(ApiError);
end-pr;

dcl-ds Status psds qualified;
  library char(10) pos(81);
end-ds;

// The four back ends: keyword, program, product, what shows it is there
dcl-ds Backends qualified dim(4);
  keyword varchar(10);
  program varchar(10);
  product varchar(20);
  check varchar(40);
end-ds;

dcl-proc Main;
  dcl-pi *n;
    backend char(10);
    keys char(1) options(*nopass);
    prompt char(5700) options(*nopass);
  end-pi;

  dcl-s current char(10);
  dcl-s i int(10);
  dcl-s was int(10);
  dcl-s problem varchar(512);
  dcl-s warning varchar(512);
  dcl-s area varchar(21);
  dcl-ds returned qualified;
    length int(5);
    text char(5698);
  end-ds;

  LoadBackends();
  current = CurrentSetting();
  for i = 1 to 4;
    if Backends(i).program = %trim(current);
      was = i;
    endif;
  endfor;

  // Prompt override: show the current choice
  if %parms() >= 3;
    returned.text = '??BACKEND(' + Backends(%max(was : 1)).keyword + ')';
    returned.length = %len(%trimr(returned.text));
    prompt = returned;
    return;
  endif;

  for i = 1 to 4;
    if Backends(i).keyword = %trim(backend);
      leave;
    endif;
  endfor;
  if i > 4;
    Send('*ESCAPE' : 'SNDEMLCFG: ' + %trim(backend) + ' is not a back end');
  endif;

  area = %trim(Status.library) + '/' + SETTING;
  if not SndEmlExists(%trim(Status.library) + '/' + Backends(i).program : '*PGM');
    Send('*ESCAPE' : 'SNDEMLCFG: the back-end program ' + Backends(i).program + ' is not in ' +
         %trim(Status.library) + ', so nothing was changed');
  endif;

  if current = '';
    problem = SndEmlRun('CRTDTAARA DTAARA(' + area + ') TYPE(*CHAR) LEN(10) VALUE(' +
                        Backends(i).program + ') TEXT(''SNDEML back end program (set by SNDEMLCFG)'')');
  else;
    problem = SndEmlRun('CHGDTAARA DTAARA(' + area + ') VALUE(' + Backends(i).program + ')');
  endif;
  if problem <> '';
    Send('*ESCAPE' : 'SNDEMLCFG: data area ' + area + ' could not be set (' + problem + ')');
  endif;

  if not Installed(i);
    warning = '  WARNING: ' + Backends(i).product + ' is not installed here (' +
              Backends(i).check + ' was not found), so SNDEML will fail until it is.';
  endif;
  if was > 0 and was <> i;
    Send('*COMP' : 'SNDEML now sends with ' + Backends(i).product + ' (' + Backends(i).program +
         '), instead of ' + Backends(was).product + '.' + warning);
  else;
    Send('*COMP' : 'SNDEML sends with ' + Backends(i).product + ' (' + Backends(i).program +
         ').' + warning);
  endif;
end-proc;

dcl-proc LoadBackends;
  Backends(1).keyword = '*CURL';
  Backends(1).program = 'SNDEMLCRL';
  Backends(1).product = 'curl';
  Backends(1).check = '/QOpenSys/pkgs/bin/curl';
  Backends(2).keyword = '*RJS';
  Backends(2).program = 'SNDEMLRJS';
  Backends(2).product = 'RJS SMTP';
  Backends(2).check = 'RJSSMTP/SMTPSEND';
  Backends(3).keyword = '*KEYESMAIL';
  Backends(3).program = 'SNDEMLKM';
  Backends(3).product = 'KeyesMail';
  Backends(3).check = 'KMLIB/KMLTXTM';
  Backends(4).keyword = '*GUMBO';
  Backends(4).program = 'SNDEMLGM';
  Backends(4).product = 'GumboMail';
  Backends(4).check = 'GUMBOMAIL/GSENDMAIL';
end-proc;

// The back-end program named in the data area; '' when there is none
dcl-proc CurrentSetting;
  dcl-pi *n char(10) end-pi;

  dcl-s name char(10);
  dcl-s library char(10);
  dcl-s area char(10) inz(SETTING);

  library = Status.library;
  exec sql
    select cast(DATA_AREA_VALUE as char(10)) into :name
      from table(QSYS2.DATA_AREA_INFO(DATA_AREA_NAME => :area,
                                      DATA_AREA_LIBRARY => :library));
  if sqlcode <> 0;
    return '';
  endif;
  return name;
end-proc;

dcl-proc Installed;
  dcl-pi *n ind;
    i int(10) const;
  end-pi;

  if i = 1;
    return access(Backends(i).check : X_OK) = 0;
  endif;
  return SndEmlExists(Backends(i).check : '*CMD');
end-proc;

dcl-proc Send;
  dcl-pi *n;
    messageType char(10) const;
    text varchar(512) const;
  end-pi;

  dcl-s messageId char(7);
  dcl-s key char(4);

  messageId = 'CPF9897';
  if messageType = '*ESCAPE';
    messageId = 'CPF9898';
  endif;
  SendProgramMessage(messageId : 'QCPFMSG   QSYS' : text : %len(text) :
                     messageType : '*PGMBDY' : 1 : key : ApiError);
end-proc;

/copy QSRC,SNDEMLCR
