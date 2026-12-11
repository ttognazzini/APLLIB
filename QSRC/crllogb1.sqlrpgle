**free
// CRLLOGB1 - Curl Email History - Purge.  The program behind command CRLPURGE.
//
// Removes what the settings (command CRLPRM, screen Log and Copies) say is old enough, for each email by the
// settings of the system that sent it: that system's active row, else the active *DEFAULT row. With neither,
// nothing of that email is removed. Days count whole days: Log Days 400 keeps today and the 400 days before it.
//   Copies      the copy folder, after Copy Days (or with the log row, when Copy Days is 0). The log row's Copy
//               Folder is then cleared, so the history knows the copy is gone.
//   Detail      the conversation with the server (CRLLGD), after Detail Days.
//   Log         the log row itself (CRLLOG) with whatever is left of it, after Log Days. A row whose copy
//               could not be removed stays, so its folder is not left behind with no row pointing at it.
// 0 days keeps that part forever.
//
// A copy folder belongs to the email's sender, so the purge needs *ALLOBJ (or the senders' authority) to remove
// them: run it from the job scheduler as a profile that has it. What could not be removed is counted in the
// completion message and tried again the next time.
//
// Ends with completion message CPF9897 giving the counts, or escape message CPF9898 when it could not run.
//
// Its tables are the ones in its own library (else the first library in the library list that has CRLLOG),
// through QTEMP aliases, as SNDCRLB1 does: no library list and no compile option needed, so a job scheduler
// can CALL it straight from its library and a plain option 14 compiles it.
//
// 2026-12-09  New.
// 2026-12-11  Finds its tables itself (FindTables), for the job scheduler, whose library list may not have them.

ctl-opt main(Main) dftactgrp(*no) actgrp(*new) option(*srcstmt : *nodebugio);

dcl-c F_OK 0;

dcl-pr access int(10) extproc('access');
  path pointer value options(*string);
  mode int(10) value;
end-pr;

// Error code for the APIs: 0 bytes, so an error is signalled.
dcl-ds ApiError qualified;
  bytesProvided int(10) inz(0);
  bytesAvailable int(10) inz(0);
end-ds;

dcl-pr SendProgramMessage extpgm('QMHSNDPM');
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

dcl-s CommandError varchar(256);

dcl-ds Psds psds qualified;
  programLibrary char(10) pos(81);
end-ds;

exec sql set option commit = *none, datfmt = *iso, closqlcsr = *endmod;


dcl-proc Main;
  dcl-pi *n end-pi;

  dcl-s logRows int(20);
  dcl-s detailLines int(20);
  dcl-s copies int(10);
  dcl-s copiesLeft int(10);
  dcl-s problem varchar(256);

  problem = FindTables();
  if problem = '';
    problem = Settings();
  endif;
  if problem = '';
    RemoveCopies(copies : copiesLeft);
    problem = RemoveDetail(detailLines);
  endif;
  if problem = '';
    problem = RemoveLogRows(logRows);
  endif;

  if problem <> '';
    SendMessage('*ESCAPE' : 'CRLPURGE: ' + problem);
  endif;
  SendMessage('*COMP' : 'CRLPURGE: ' + %char(logRows) + ' email(s) removed from the log, ' +
              %char(detailLines) + ' line(s) of server conversation, ' + %char(copies) + ' copy folder(s).' +
              Note(copiesLeft));
end-proc;


// The tables: QTEMP aliases CRLPRM, CRLLOG, CRLLGD and CRLLGI for the ones in this program's library, else in
// the first library in the library list that has CRLLOG.
dcl-proc FindTables;
  dcl-pi *n varchar(256) end-pi;

  dcl-s library varchar(10);
  dcl-s found int(10);
  dcl-s name varchar(10);
  dcl-s statement varchar(200);

  library = %trim(Psds.programLibrary);
  exec sql select count(*) into :found from QSYS2.SYSTABLES
            where SYSTEM_TABLE_SCHEMA = :library and SYSTEM_TABLE_NAME = 'CRLLOG';
  if sqlcode <> 0 or found = 0;
    exec sql
      select trim(l.SYSTEM_SCHEMA_NAME) into :library
        from QSYS2.LIBRARY_LIST_INFO l
        join QSYS2.SYSTABLES t on t.SYSTEM_TABLE_SCHEMA = l.SYSTEM_SCHEMA_NAME and t.SYSTEM_TABLE_NAME = 'CRLLOG'
       order by l.ORDINAL_POSITION
       fetch first row only;
    if sqlcode <> 0;
      return 'table CRLLOG is not in library ' + %trim(Psds.programLibrary) + ' or the library list';
    endif;
  endif;

  for found = 1 to 4;
    name = %subst('CRLPRMCRLLOGCRLLGDCRLLGI' : found * 6 - 5 : 6);
    statement = 'create or replace alias QTEMP.' + name + ' for ' + library + '.' + name;
    exec sql execute immediate :statement;
    if sqlcode < 0;
      return 'alias QTEMP.' + name + ' could not be made: ' + SqlMessage();
    endif;
  endfor;
  return '';
end-proc;


// Each email's settings, in QTEMP.CRLPRG: its log id, the date it was sent, its copy folder and the days to
// keep each part, from its system's active row or else the active *DEFAULT row (the whole row, as SNDCURLEML
// takes it). Emails with no row at all are left out, so nothing of them is removed.
dcl-proc Settings;
  dcl-pi *n varchar(256) end-pi;

  exec sql drop table QTEMP.CRLPRG if exists;
  exec sql
    create table QTEMP.CRLPRG as (
      select l.CRLLOGIDN as LOGID, date(l.CRTDTM) as SENT, l.CPYPTH as COPY,
             coalesce(s.LOGDYS, d.LOGDYS) as LOGDAYS, coalesce(s.DTLDYS, d.DTLDYS) as DETAILDAYS,
             coalesce(s.CPYDYS, d.CPYDYS) as COPYDAYS
        from QTEMP.CRLLOG l
        left join QTEMP.CRLPRM s on s.SYSNME = l.SYSNME and s.ACVROW = '1'
        left join QTEMP.CRLPRM d on d.SYSNME = '*DEFAULT' and d.ACVROW = '1'
       where s.CRLPRMIDN is not null or d.CRLPRMIDN is not null
    ) with data;
  if sqlcode < 0;
    return 'the log could not be read: ' + SqlMessage();
  endif;
  return '';
end-proc;


// Remove the copy folders past Copy Days, or past Log Days when Copy Days is 0, and clear the log row's
// Copy Folder. A folder already gone just has its Copy Folder cleared.
dcl-proc RemoveCopies;
  dcl-pi *n;
    removed int(10);
    left int(10);
  end-pi;

  dcl-s logId int(20);
  dcl-s folder varchar(100);

  removed = 0;
  left = 0;
  exec sql declare CopyCursor cursor for
    select LOGID, trim(COPY)
      from QTEMP.CRLPRG
     where COPY <> ''
       and ((COPYDAYS > 0 and SENT < current date - COPYDAYS days)
         or (COPYDAYS = 0 and LOGDAYS > 0 and SENT < current date - LOGDAYS days))
     order by LOGID;
  exec sql open CopyCursor;
  dow 1 = 1;
    exec sql fetch CopyCursor into :logId, :folder;
    if sqlcode <> 0;
      leave;
    endif;
    // only ever the email's own folder, named after its log id under a copy path: never / or anything else
    if %len(folder) <= %len(%char(logId)) + 2 or
       %subst(folder : %len(folder) - %len(%char(logId))) <> '/' + %char(logId);
      left += 1;
      CommandError = folder + ' is not the folder of log id ' + %char(logId) + ', so it was left alone.';
      iter;
    endif;
    if access(folder : F_OK) = 0;
      // SUBTREE(*ALL) removes the files in it too; RMVLNK can't be given with it (CPDA0B8, 12/11)
      if not RunCommand('RMVDIR DIR(''' + %scanrpl('''' : '''''' : folder) + ''') SUBTREE(*ALL)')
         or access(folder : F_OK) = 0;
        left += 1;
        iter;
      endif;
    endif;
    exec sql update QTEMP.CRLLOG set CPYPTH = '' where CRLLOGIDN = :logId;
    exec sql update QTEMP.CRLPRG set COPY = '' where LOGID = :logId;
    removed += 1;
  enddo;
  exec sql close CopyCursor;
end-proc;


// Remove the conversation with the server past Detail Days
dcl-proc RemoveDetail;
  dcl-pi *n varchar(256);
    removed int(20);
  end-pi;

  removed = 0;
  exec sql
    delete from QTEMP.CRLLGD
     where CRLLOGIDN in (select LOGID from QTEMP.CRLPRG
                          where DETAILDAYS > 0 and SENT < current date - DETAILDAYS days);
  if sqlcode < 0;
    return 'the server conversation could not be removed: ' + SqlMessage();
  endif;
  exec sql get diagnostics :removed = ROW_COUNT;
  return '';
end-proc;


// Remove the log rows past Log Days, with any conversation left and their CRLLGI items.
// A row whose copy is still there stays.
dcl-proc RemoveLogRows;
  dcl-pi *n varchar(256);
    removed int(20);
  end-pi;

  removed = 0;
  exec sql
    delete from QTEMP.CRLLGD
     where CRLLOGIDN in (select LOGID from QTEMP.CRLPRG
                          where LOGDAYS > 0 and SENT < current date - LOGDAYS days and COPY = '');
  if sqlcode < 0;
    return 'the server conversation could not be removed: ' + SqlMessage();
  endif;
  // its addresses and attachments (CRLLGI) go with the row: resend needs them as long as the row is there
  exec sql
    delete from QTEMP.CRLLGI
     where CRLLOGIDN in (select LOGID from QTEMP.CRLPRG
                          where LOGDAYS > 0 and SENT < current date - LOGDAYS days and COPY = '');
  if sqlcode < 0;
    return 'the addresses and attachments could not be removed: ' + SqlMessage();
  endif;
  exec sql
    delete from QTEMP.CRLLOG
     where CRLLOGIDN in (select LOGID from QTEMP.CRLPRG
                          where LOGDAYS > 0 and SENT < current date - LOGDAYS days and COPY = '');
  if sqlcode < 0;
    return 'the log rows could not be removed: ' + SqlMessage();
  endif;
  exec sql get diagnostics :removed = ROW_COUNT;
  return '';
end-proc;


// The end of the completion message when some copies are still there
dcl-proc Note;
  dcl-pi *n varchar(200);
    left int(10) const;
  end-pi;

  if left = 0;
    return '';
  endif;
  return ' ' + %char(left) + ' copy folder(s) could not be removed, so they and their log rows stay until ' +
         'the next purge (a folder belongs to its sender: the purge needs *ALLOBJ). Last error: ' + CommandError;
end-proc;


// Run a CL command; on failure CommandError says why.
dcl-proc RunCommand;
  dcl-pi *n ind;
    command varchar(1000) const;
  end-pi;

  dcl-s cmd varchar(1000);
  dcl-s started timestamp;

  cmd = command;
  started = %timestamp(*sys);
  exec sql call QSYS2.QCMDEXC(:cmd);
  if sqlcode >= 0;
    return *on;
  endif;
  exec sql get diagnostics condition 1 :CommandError = MESSAGE_TEXT;
  exec sql
    // the real reason, not SQL0443 or CPF0001/CPF0006 around it; cast, since MESSAGE_TEXT is UTF-16 and an
    // interactive job may be CCSID 65535 (SQL0332, Tim's CRLPURGE test 12/11)
    select cast(MESSAGE_ID concat ': ' concat trim(MESSAGE_TEXT) as varchar(256) ccsid 37) into :CommandError
      from table(QSYS2.JOBLOG_INFO('*'))
     where MESSAGE_TYPE in ('ESCAPE', 'DIAGNOSTIC') and MESSAGE_ID not like 'SQL%'
       and MESSAGE_ID not in ('CPF0001', 'CPF0006')
       and MESSAGE_TIMESTAMP >= :started
     order by ORDINAL_POSITION desc
     fetch first row only;
  return *off;
end-proc;


// The message of the last SQL statement that failed.
dcl-proc SqlMessage;
  dcl-pi *n varchar(256) end-pi;

  dcl-s text varchar(256);

  exec sql get diagnostics condition 1 :text = MESSAGE_TEXT;
  return text;
end-proc;


// Send the completion or escape message to the command's caller.
dcl-proc SendMessage;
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
  SendProgramMessage(messageId : 'QCPFMSG   *LIBL' : text : %len(text) :
                     messageType : '*PGMBDY' : 1 : key : ApiError);
end-proc;
