**free
// DUPSPFB1 - Duplicate a spooled file.
//             The program behind command APLLIB/DUPSPLF.
//
// Reads the original spooled file's attributes (QUSRSPLA, format
// SPLA0200), changes the ones the command gives (name, output queue, form
// type, copies, user data), creates a new spooled file with them
// (QSPCRTSP) and copies the original's data into it (QSPOPNSP, QSPGETSP,
// QSPPUTSP).  Every other attribute is the original's, including hold and
// save, so a held original gives a held copy.  The copy belongs to the job
// that runs the command (in a host server job, such as ODBC, the system
// puts it in the user's QPRTJOB).
//
// Replaces TAATOOL/DUPSPLF (TAA Productivity Tools, a paid product we no
// longer want to depend on).  The keywords the callers use are the same.
//
// Ends with completion message CPF9897, or escape message CPF9898 when
// the original or the output queue isn't found or the copy fails.  The
// earlier version of this program ignored every API error.  In a CL
// program use MONMSG MSGID(CPF9898).
//
// SPLA0200 offsets used here were checked on WINCHTST 2026-12-15 against
// a spooled file with known values (see C:\Web Dev\DUPSPLF\README.md).
//
// Runs without APLLIB in the library list when called as APLLIB/DUPSPLF:
// the command names APLLIB/DUPSPFB1 and APLLIB/DUPSPFP1, every system
// program and the message file are named with QSYS/, and the user space is
// in QTEMP.  Keep it that way: nothing found through the library list.
//
// 2026-02-12  First version (output queue and user data only).
// 2026-12-15  Rewritten: NEWSPLF, FORMTYPE, COPIES; errors are reported.
//             Ticket 4477.
// 2026-12-16  System programs and QCPFMSG named with QSYS/ (no library
//             list needed).  Ticket 4477.

ctl-opt main(Main) dftactgrp(*no) actgrp(*new)
        option(*srcstmt : *nodebugio);

// Error code for the APIs: 0 bytes, so an error is signalled
dcl-ds ApiError qualified;
  bytesProvided int(10) inz(0);
  bytesAvailable int(10) inz(0);
end-ds;

// The spooled file attributes, format SPLA0200 (only the fields we change)
dcl-ds SplfAttr qualified;
  data char(8000);
  fileName char(10) pos(75);
  fileNumber int(10) pos(85);
  formType char(10) pos(89);
  userData char(10) pos(99);
  totalCopies int(10) pos(173);
  copiesLeft int(10) pos(177);
  outqName char(10) pos(191);
  outqLibrary char(10) pos(201);
end-ds;

// Object description, format OBJD0100 (to find an output queue's library)
dcl-ds ObjectDesc qualified;
  data char(90);
  library char(10) pos(39);      // "return library": where *LIBL/*CURLIB found it
end-ds;

// A qualified name as a command passes it: name, then library
dcl-ds QualifiedName qualified template;
  name char(10);
  library char(10);
end-ds;

dcl-pr RetrieveSplfAttr extpgm('QSYS/QUSRSPLA');
  receiver char(8000) options(*varsize);
  receiverLength int(10) const;
  format char(8) const;
  qualifiedJob char(26) const;
  internalJobId char(16) const;
  internalSplfId char(16) const;
  splfName char(10) const;
  splfNumber int(10) const;
  errorCode likeds(ApiError) options(*nopass);
end-pr;

dcl-pr RetrieveObjectDesc extpgm('QSYS/QUSROBJD');
  receiver char(90) options(*varsize);
  receiverLength int(10) const;
  format char(8) const;
  qualifiedObject char(20) const;
  objectType char(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr CreateUserSpace extpgm('QSYS/QUSCRTUS');
  qualifiedName char(20) const;
  extendedAttribute char(10) const;
  initialSize int(10) const;
  initialValue char(1) const;
  publicAuthority char(10) const;
  description char(50) const;
  replace char(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr ChangeUserSpaceAttr extpgm('QSYS/QUSCUSAT');
  returnedLibrary char(10);
  qualifiedName char(20) const;
  attributes char(13) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr DeleteUserSpace extpgm('QSYS/QUSDLTUS');
  qualifiedName char(20) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr OpenSplf extpgm('QSYS/QSPOPNSP');
  handle int(10);
  qualifiedJob char(26) const;
  internalJobId char(16) const;
  internalSplfId char(16) const;
  splfName char(10) const;
  splfNumber int(10) const;
  numberOfBuffers int(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr GetSplfData extpgm('QSYS/QSPGETSP');
  handle int(10) const;
  userSpace char(20) const;
  format char(8) const;
  bufferNumber int(10) const;
  endOfOpenFile char(10) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr CreateSplf extpgm('QSYS/QSPCRTSP');
  handle int(10);
  attributes char(8000) options(*varsize) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr PutSplfData extpgm('QSYS/QSPPUTSP');
  handle int(10) const;
  userSpace char(20) const;
  errorCode likeds(ApiError);
end-pr;

dcl-pr CloseSplf extpgm('QSYS/QSPCLOSP');
  handle int(10) const;
  errorCode likeds(ApiError);
end-pr;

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

dcl-ds Psds psds qualified;
  messageId char(7) pos(40);
  exceptionData char(80) pos(91);
end-ds;

// The data is copied through this user space; deleted at the end
dcl-c USER_SPACE 'DUPSPFUS  QTEMP';


dcl-proc Main;
  dcl-pi *n;
    fileParm char(10) const;
    newNameParm char(10) const;
    jobParm char(26) const;
    numberParm int(10) const;
    outqParm likeds(QualifiedName) const;
    formTypeParm char(10) const;
    copiesParm int(10) const;
    userDataParm char(10) const;
  end-pi;

  dcl-s original varchar(80);
  dcl-s outqLibrary char(10);
  dcl-s inHandle int(10);
  dcl-s outHandle int(10);
  dcl-s step varchar(40);
  dcl-s inOpen ind inz(*off);
  dcl-s outOpen ind inz(*off);
  dcl-s spaceMade ind inz(*off);
  dcl-s failed ind inz(*off);
  dcl-s text varchar(512);
  dcl-s returnedLibrary char(10);

  original = %trim(fileParm) + ' number ' + SplfNumberText(numberParm) +
             ' of job ' + JobText(jobParm);

  // The output queue must exist; *LIBL and *CURLIB give its real library
  if outqParm.name <> '*SAME';
    outqLibrary = QueueLibrary(outqParm);
    if outqLibrary = *blanks;
      Fail('output queue ' + %trim(outqParm.library) + '/' +
           %trim(outqParm.name) + ' not found');
      return;
    endif;
  endif;

  monitor;
    step = 'reading the attributes of';
    RetrieveSplfAttr(SplfAttr.data : %size(SplfAttr.data) : 'SPLA0200' :
                     jobParm : ' ' : ' ' : fileParm : numberParm : ApiError);
    original = %trim(fileParm) + ' number ' + %char(SplfAttr.fileNumber) +
               ' of job ' + JobText(jobParm);

    // The attributes the command changes; the rest stay the original's
    if newNameParm <> '*SAME';
      SplfAttr.fileName = newNameParm;
    endif;
    if outqParm.name <> '*SAME';
      SplfAttr.outqName = outqParm.name;
      SplfAttr.outqLibrary = outqLibrary;
    endif;
    if formTypeParm <> '*SAME';
      SplfAttr.formType = formTypeParm;
    endif;
    if copiesParm > 0;
      SplfAttr.totalCopies = copiesParm;
      SplfAttr.copiesLeft = copiesParm;
    endif;
    if userDataParm <> '*SAME';
      SplfAttr.userData = userDataParm;
    endif;

    step = 'making a work space for';
    CreateUserSpace(USER_SPACE : 'DUPSPLF' : 65535 : x'00' : '*ALL' :
                    'DUPSPLF work space' : '*YES' : ApiError);
    spaceMade = *on;
    // Let the space grow to hold the whole file: key 3 = automatic extend
    ChangeUserSpaceAttr(returnedLibrary : USER_SPACE :
                        x'00000001' + x'00000003' + x'00000001' + '1' :
                        ApiError);

    step = 'opening';
    OpenSplf(inHandle : jobParm : ' ' : ' ' : fileParm :
             SplfAttr.fileNumber : -1 : ApiError);
    inOpen = *on;
    step = 'reading the data of';
    GetSplfData(inHandle : USER_SPACE : 'SPFR0200' : -1 : '*ERROR' :
                ApiError);

    step = 'creating the copy of';
    CreateSplf(outHandle : SplfAttr.data : ApiError);
    outOpen = *on;
    step = 'writing the copy of';
    PutSplfData(outHandle : USER_SPACE : ApiError);
    step = 'closing the copy of';
    outOpen = *off;
    CloseSplf(outHandle : ApiError);
  on-error;
    failed = *on;
    text = 'could not duplicate ' + original + ': ' + step + ' it failed (' +
           Psds.messageId + ' ' + %trim(Psds.exceptionData) + ')';
  endmon;

  // Tidy up whatever was opened, without hiding the first error
  monitor;
    if outOpen;
      CloseSplf(outHandle : ApiError);
    endif;
  on-error;
  endmon;
  monitor;
    if inOpen;
      CloseSplf(inHandle : ApiError);
    endif;
  on-error;
  endmon;
  monitor;
    if spaceMade;
      DeleteUserSpace(USER_SPACE : ApiError);
    endif;
  on-error;
  endmon;

  if failed;
    Fail(text);
    return;
  endif;

  text = 'duplicated ' + original + ' as ' + %trim(SplfAttr.fileName);
  if outqParm.name <> '*SAME';
    text += ' on output queue ' + %trim(outqLibrary) + '/' +
            %trim(outqParm.name);
  endif;
  SendMessage('*COMP' : 'DUPSPLF: ' + text + '.');
end-proc;


// The library an output queue is in (blank = not found).  *LIBL and
// *CURLIB are resolved the way the system does.
dcl-proc QueueLibrary;
  dcl-pi *n char(10);
    queue likeds(QualifiedName) const;
  end-pi;

  monitor;
    RetrieveObjectDesc(ObjectDesc.data : %size(ObjectDesc.data) : 'OBJD0100' :
                       queue.name + queue.library : '*OUTQ' : ApiError);
  on-error;
    return *blanks;
  endmon;
  return ObjectDesc.library;
end-proc;


dcl-proc SplfNumberText;
  dcl-pi *n varchar(10);
    number int(10) const;
  end-pi;

  select;
    when number = 0;
      return '*ONLY';
    when number = -1;
      return '*LAST';
  endsl;
  return %char(number);
end-proc;


// The job as number/user/name, or * for the job running the command
dcl-proc JobText;
  dcl-pi *n varchar(28);
    job char(26) const;
  end-pi;

  if %subst(job : 1 : 1) = '*';
    return '*';
  endif;
  return %trim(%subst(job : 21 : 6)) + '/' + %trim(%subst(job : 11 : 10)) +
         '/' + %trim(%subst(job : 1 : 10));
end-proc;


dcl-proc Fail;
  dcl-pi *n;
    problem varchar(512) const;
  end-pi;

  // CPF9898 adds a period of its own
  SendMessage('*ESCAPE' : 'DUPSPLF: ' + problem);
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
  SendProgramMessage(messageId : 'QCPFMSG   QSYS' : data :
                     %min(%len(text) : 512) : messageType : '*PGMBDY' : 1 :
                     key : ApiError);
end-proc;
