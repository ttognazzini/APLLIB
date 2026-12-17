**free
// MOVSPLB1 - Move spooled files from one output queue to another.
//             The program behind command APLLIB/MOVSPLF.
//
// Every spooled file on the from queue that matches all the selections
// (file, status, form type, user data, user) is moved to the to queue with
// CHGSPLFA OUTQ, oldest first, so they keep their order.  Only the output
// queue changes: status (ready, held, saved), number, pages and every other
// attribute stay as they were.  Files that are open, being written, printing,
// waiting on a message or being sent are left where they are; the completion
// message says how many.
//
// Replaces TK/MOVESPLF, a copy of the TAA Productivity Tools command MOVSPLF
// (a paid product we no longer want to depend on).  Same keywords, so a
// caller changes only the command name.  One difference: nothing to move is
// not an error here (TAA's ended with escape CPF9898 or TAA9891).
//
// Ends with completion message CPF9897 ("n spooled files moved from ... to
// ..."), or escape message CPF9898 when a queue doesn't exist, both queues
// are the same, or a file could not be moved (each of those gets a
// diagnostic message first).  In a CL program use MONMSG MSGID(CPF9898).
//
// 2026-12-11  New.  Ticket 4388.
// 2026-12-17  QMHSNDPM and QCPFMSG named QSYS/: nothing is found through the library list.

ctl-opt main(Main) dftactgrp(*no) actgrp(*new)
        option(*srcstmt : *nodebugio);

// Error code for the APIs: 0 bytes, so an error is signalled.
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

// A qualified object name as a command passes it: name, then library
dcl-ds QualifiedName qualified template;
  name char(10);
  library char(10);
end-ds;

dcl-s CommandError varchar(512);


dcl-proc Main;
  dcl-pi *n;
    fromQueueParm likeds(QualifiedName) const;
    toQueueParm likeds(QualifiedName) const;
    fileParm char(10) const;
    statusParm char(4) const;
    formTypeParm char(10) const;
    userDataParm char(10) const;
    userParm char(10) const;
  end-pi;

  dcl-s fromLibrary varchar(10);
  dcl-s toLibrary varchar(10);
  dcl-s fromQueue varchar(21);
  dcl-s toQueue varchar(21);
  dcl-s fileName varchar(10);
  dcl-s statusName varchar(10);
  dcl-s formType varchar(10);
  dcl-s userData varchar(10);
  dcl-s userName varchar(10);
  dcl-s jobName varchar(28);
  dcl-s splfName varchar(10);
  dcl-s splfNumber int(10);
  dcl-s moved int(10);
  dcl-s failed int(10);
  dcl-s leftBusy int(10);
  dcl-s text varchar(512);

  exec sql set option commit = *none, closqlcsr = *endmod, naming = *sys;

  // Both queues must exist; *LIBL and *CURLIB are resolved to the real library
  fromLibrary = QueueLibrary(fromQueueParm);
  if fromLibrary = '';
    Fail('output queue ' + %trim(fromQueueParm.library) + '/' +
         %trim(fromQueueParm.name) + ' not found');
    return;
  endif;
  toLibrary = QueueLibrary(toQueueParm);
  if toLibrary = '';
    Fail('output queue ' + %trim(toQueueParm.library) + '/' +
         %trim(toQueueParm.name) + ' not found');
    return;
  endif;
  fromQueue = fromLibrary + '/' + %trim(fromQueueParm.name);
  toQueue = toLibrary + '/' + %trim(toQueueParm.name);
  if fromQueue = toQueue;
    Fail('the from and to output queues are the same (' + fromQueue + ')');
    return;
  endif;

  // The selections, as SPOOLED_FILE_INFO shows them ('' = any)
  fileName = %trim(fileParm);
  if fileName = '*ALL';
    fileName = '';
  endif;
  select;
    when statusParm = 'RDY';
      statusName = 'READY';
    when statusParm = 'HLD';
      statusName = 'HELD';
    when statusParm = 'SAV';
      statusName = 'SAVED';
    when statusParm = 'CLO';
      statusName = 'CLOSED';
    other;
      statusName = '';
  endsl;
  formType = %trim(formTypeParm);
  if formType = '*ALL';
    formType = '';
  endif;
  userData = %trimr(userDataParm);
  if userData = '*ALL';
    userData = '';
  endif;
  userName = %trim(userParm);
  if userName = '*CURRENT';
    exec sql values user into :userName;
  endif;

  // Oldest first, so the files keep their order on the to queue
  exec sql declare Files cursor for
    select QUALIFIED_JOB_NAME, SPOOLED_FILE_NAME, SPOOLED_FILE_NUMBER
      from table(QSYS2.SPOOLED_FILE_INFO(USER_NAME => :userName,
                                         OUTPUT_QUEUE => :fromQueue)) s
     where STATUS in ('READY', 'HELD', 'SAVED', 'CLOSED')
       and (:statusName = '' or STATUS = :statusName)
       and (:fileName = '' or SPOOLED_FILE_NAME = :fileName)
       and (:formType = '' or rtrim(FORM_TYPE) = :formType)
       and (:userData = '' or rtrim(USER_DATA) = :userData)
     order by CREATION_TIMESTAMP, QUALIFIED_JOB_NAME, SPOOLED_FILE_NUMBER;
  exec sql open Files;
  if sqlcode < 0;
    Fail('could not list the spooled files on ' + fromQueue + ' (SQLCODE ' +
         %char(sqlcode) + ')');
    return;
  endif;

  dow '1';
    exec sql fetch Files into :jobName, :splfName, :splfNumber;
    if sqlcode <> 0;
      leave;
    endif;
    if RunCommand('CHGSPLFA FILE(' + splfName + ') JOB(' + jobName +
                  ') SPLNBR(' + %char(splfNumber) + ') OUTQ(' + toQueue + ')');
      moved += 1;
    else;
      failed += 1;
      SendMessage('*DIAG' : 'MOVSPLF: ' + splfName + ' number ' +
                  %char(splfNumber) + ' of job ' + jobName + ' not moved: ' +
                  CommandError);
    endif;
  enddo;
  exec sql close Files;

  // Matching files that were busy (open, being written, printing...) stay put
  exec sql
    select count(*) into :leftBusy
      from table(QSYS2.SPOOLED_FILE_INFO(USER_NAME => :userName,
                                         OUTPUT_QUEUE => :fromQueue)) s
     where STATUS not in ('READY', 'HELD', 'SAVED', 'CLOSED')
       and (:statusName = '' or STATUS = :statusName)
       and (:fileName = '' or SPOOLED_FILE_NAME = :fileName)
       and (:formType = '' or rtrim(FORM_TYPE) = :formType)
       and (:userData = '' or rtrim(USER_DATA) = :userData);
  if sqlcode <> 0;
    leftBusy = 0;
  endif;

  text = %char(moved) + ' spooled file';
  if moved <> 1;
    text += 's';
  endif;
  text += ' moved from ' + fromQueue + ' to ' + toQueue;
  if leftBusy > 0;
    text += '; ' + %char(leftBusy) + ' left on ' + fromQueue +
            ' because they are open, being written or printing';
  endif;
  if failed > 0;
    Fail(text + '; ' + %char(failed) + ' could not be moved (see the messages' +
         ' before this one)');
    return;
  endif;
  SendMessage('*COMP' : 'MOVSPLF: ' + text + '.');
end-proc;


// The library an output queue is in ('' = not found).  *LIBL and *CURLIB
// are looked up the way the system does.
dcl-proc QueueLibrary;
  dcl-pi *n varchar(10);
    queue likeds(QualifiedName) const;
  end-pi;

  dcl-s library varchar(10);
  dcl-s name varchar(10);
  dcl-s found varchar(10) inz('');

  library = %trim(queue.library);
  name = %trim(queue.name);
  exec sql
    select OBJLIB into :found
      from table(QSYS2.OBJECT_STATISTICS(:library, '*OUTQ', :name)) o
     fetch first row only;
  if sqlcode <> 0;
    return '';
  endif;
  return %trim(found);
end-proc;


// Run a CL command.  *OFF = it failed, and CommandError says why.
dcl-proc RunCommand;
  dcl-pi *n ind;
    command varchar(1000) const;
  end-pi;

  dcl-s cmd varchar(1000);
  dcl-s before int(10);

  cmd = command;
  // Only messages that arrive after this point belong to this command
  exec sql
    select coalesce(max(ORDINAL_POSITION), 0) into :before
      from table(QSYS2.JOBLOG_INFO('*'));
  exec sql call QSYS2.QCMDEXC(:cmd);
  if sqlcode >= 0;
    return *on;
  endif;
  exec sql get diagnostics condition 1 :CommandError = MESSAGE_TEXT;
  exec sql
    // cast to CCSID 37: a job with CCSID 65535 cannot take the job log's Unicode text
    select cast(MESSAGE_ID concat ': ' concat trim(MESSAGE_TEXT) as varchar(512) ccsid 37)
      into :CommandError
      from table(QSYS2.JOBLOG_INFO('*'))
     where MESSAGE_TYPE = 'ESCAPE' and MESSAGE_ID not like 'SQL%'
       and ORDINAL_POSITION > :before
     order by ORDINAL_POSITION
     fetch first row only;
  return *off;
end-proc;


dcl-proc Fail;
  dcl-pi *n;
    problem varchar(512) const;
  end-pi;

  // CPF9898 adds a period of its own
  SendMessage('*ESCAPE' : 'MOVSPLF: ' + problem);
end-proc;


// Send a message to the program that ran the command.
dcl-proc SendMessage;
  dcl-pi *n;
    messageType char(10) const;
    text varchar(600) const;
  end-pi;

  dcl-s messageId char(7);
  dcl-s key char(4);
  dcl-s data char(512);

  messageId = 'CPF9897';
  if messageType = '*ESCAPE';
    messageId = 'CPF9898';
  endif;
  data = text;
  SendProgramMessage(messageId : 'QCPFMSG   QSYS' : data : %min(%len(text) : 512) :
                     messageType : '*PGMBDY' : 1 : key : ApiError);
end-proc;
