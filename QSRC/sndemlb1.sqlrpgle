**free
// SNDEMLB1 - Send an email.  The program behind command APLLIB/SNDEML.
//
// Programs call SNDEML and never a mail product directly, so APLLIB works
// on any system whatever mail product it has.  This program does all the
// work that is the same for every product, then calls one back end that
// only turns the email into its product's command:
//   1. picks the back end: SERVICE, else the program named in data area
//      SNDEMLPGM in this program's library (created naming SNDEMLCRL,
//      curl, when it isn't there; command SNDEMLCFG changes it);
//   2. checks every To, Cc and Bcc address with APLLIB's #$VEML2, and
//      turns *CURRENT into the job user's address (GETEML's program);
//   3. makes each spooled file into a file in a private work directory
//      under /tmp/sndeml: a PDF with SPLTOPDF, or text; *BODY puts the
//      report's text in the message;
//   4. puts every attachment at a short path ending in the name to show
//      (copying it when its own path is long or its name differs);
//   5. writes the message (MSG, then MSGSTMF, then any *BODY reports) to a
//      UTF-8 stream file;
//   6. calls the back end, then deletes the work directory and, with
//      DLTSPLF(*YES), the spooled files.
// The back ends, their parameters and the rules they follow are in /COPY
// member SNDEMLCP.
//
// Ends with completion message CPF9897 saying what was sent, or escape
// message CPF9898 saying what went wrong.
//
// 2026-12-10  New.  Ticket 4403.
// 2026-12-11  MSG and MSGSTMF together.  Old work folders are found again in a job with
//             CCSID 65535 (PATH_NAME cast to CCSID 37; it failed with SQL0332), and the
//             paths and text passed to the IFS services are declared CCSID 37.  Ticket 4403.
//             *CURRENT is taken in any case.
// 2026-12-16  Runs with APLLIB off the library list: the APIs and QCPFMSG are named in QSYS,
//             GETEMLB1 in this program's library, binding directory APLLIB/APLLIB.
ctl-opt main(Main) dftactgrp(*no) actgrp(*new) bnddir('QSYS/QC2LE' : 'APLLIB/APLLIB')
        option(*srcstmt : *nodebugio);

// Options are here, not on the compile command: it is a plain PDM option 14
exec sql set option commit = *none;

/copy QSRC,SNDEMLCP

// APLLIB's email address check (BASFNCV1): a message, or blanks when valid.
// Declared here, not copied from BASFNCV1PR, which brings its own PSDS.
dcl-pr #$VEML2 char(50) extproc('#$VEML2');
  email varchar(100) value;
end-pr;

dcl-c DEFAULT_BACKEND 'SNDEMLCRL';
dcl-c SETTING 'SNDEMLPGM';
dcl-c WORK_ROOT '/tmp/sndeml';
dcl-c WORK_FILE 'SNDEMLW';
dcl-c MAX_SPOOLED 20;
dcl-c MAX_ATTACH 25;
dcl-c MAX_TEXT 2000000;               // characters of message or report text
dcl-c CRLF x'0D25';

// The parameters as the command passes them
dcl-ds AddressParm qualified template;
  count int(5);
  address char(256) dim(SNDEML_MAX_ADDRESSES);
end-ds;
// A list of lists (SPLF, ATTACH): a count, then each entry's offset from
// the start of the parameter.  *NONE comes as an entry with no elements.
dcl-ds ListParm qualified template;
  count int(5);
  offset int(5) dim(MAX_ATTACH);
end-ds;
dcl-ds SpooledEntry qualified template;
  elements int(5);
  file char(10);
  job char(28);                       // * or number/user/name
  number int(10);
  sendAs char(5);
  name char(128);
end-ds;
dcl-ds AttachEntry qualified template;
  elements int(5);
  path varchar(1024);
  name char(128);
end-ds;

// IFS
dcl-pr openFile int(10) extproc('open');
  path pointer value options(*string);
  flags int(10) value;
  mode uns(10) value options(*nopass);
  ccsid uns(10) value options(*nopass);
end-pr;
dcl-pr readFile int(10) extproc('read');
  descriptor int(10) value;
  buffer pointer value;
  length uns(10) value;
end-pr;
dcl-pr closeFile int(10) extproc('close');
  descriptor int(10) value;
end-pr;
dcl-pr access int(10) extproc('access');
  path pointer value options(*string);
  mode int(10) value;
end-pr;
dcl-c O_RDONLY 1;
dcl-c O_CCSID 32;
dcl-c O_TEXTDATA 16777216;
dcl-c R_OK 4;

dcl-ds ApiError qualified;
  bytesProvided int(10) inz(0);
  bytesAvailable int(10) inz(0);
end-ds;
dcl-ds ApiErrorReturned qualified;
  bytesProvided int(10) inz(%size(ApiErrorReturned));
  bytesAvailable int(10) inz(0);
  messageId char(7);
  reserved char(1);
  data char(240);
end-ds;
dcl-pr SendProgramMessage extpgm('QSYS/QMHSNDPM');
  messageId char(7) const;
  messageFile char(20) const;
  messageData char(3000) const;
  dataLength int(10) const;
  messageType char(10) const;
  callStackEntry char(10) const;
  callStackCounter int(10) const;
  messageKey char(4);
  errorCode likeds(ApiError);
end-pr;
dcl-pr SpooledFileAttributes extpgm('QSYS/QUSRSPLA');
  receiver char(1500);
  receiverLength int(10) const;
  format char(8) const;
  job char(26) const;
  internalJob char(16) const;
  internalSpooledFile char(16) const;
  splfName char(10) const;
  splfNumber int(10) const;
  errorCode likeds(ApiErrorReturned);
end-pr;
// SPLA0100, the part used
dcl-ds Spla qualified;
  all char(1500);
  jobName char(10) overlay(all : 41);
  jobUser char(10) overlay(all : 51);
  jobNumber char(6) overlay(all : 61);
  file char(10) overlay(all : 67);
  number int(10) overlay(all : 77);
  userData char(10) overlay(all : 91);
end-ds;

dcl-s AddressProgram char(21);
dcl-pr GetEmailAddress extpgm(AddressProgram);
  address char(50);
end-pr;

dcl-ds Status psds qualified;
  program char(10) pos(1);
  exceptionId char(7) pos(40);
  library char(10) pos(81);
  jobNumber char(6) pos(264);
  currentUser char(10) pos(358);
end-ds;

dcl-ds Email likeds(SndEmlEmail_t) inz;
dcl-ds Result likeds(SndEmlResult_t) inz;
dcl-s BackendName char(21);
dcl-pr Backend extpgm(BackendName);
  email likeds(SndEmlEmail_t) const;
  result likeds(SndEmlResult_t);
end-pr;

// The spooled files sent, to delete them afterwards with DLTSPLF(*YES)
dcl-ds Sent qualified dim(MAX_SPOOLED);
  file char(10);
  job varchar(28);
  number int(10);
end-ds;
dcl-s SentCount int(10);

dcl-s WorkDir varchar(256);
dcl-s WorkFileMade ind;
dcl-s ReportText sqltype(clob : 2000000);   // *BODY reports, in order
dcl-s Text sqltype(clob : 2000000);         // one report, or the message
// CCSID 37 for SQL: in a job with CCSID 65535 (a green screen) the IFS services' Unicode
// parameters can't take an untagged host variable (SQL0332)
exec sql declare :Text variable ccsid 37;
dcl-s ThisSystem char(8);

dcl-proc Main;
  dcl-pi *n;
    toIn likeds(AddressParm);
    subject varchar(256);
    ccIn likeds(AddressParm);
    bccIn likeds(AddressParm);
    msg varchar(5000);
    msgStmf varchar(5000);
    msgType char(5);
    splfIn likeds(ListParm);
    attachIn likeds(ListParm);
    fromIn char(256);
    replyIn char(256);
    dltSplf char(4);
    service char(10);
  end-pi;

  dcl-s i int(10);
  dcl-s problem varchar(512);
  dcl-s backendShort varchar(10);
  dcl-s done varchar(3000);

  monitor;
    exec sql values current server into :ThisSystem;
    Email.system = ThisSystem;
    BackendName = ChooseBackend(service);
    backendShort = %trim(%subst(BackendName : %scan('/' : BackendName) + 1));

    AddAddresses(toIn : 'To' : Email.to : Email.toCount);
    AddAddresses(ccIn : 'Cc' : Email.cc : Email.ccCount);
    AddAddresses(bccIn : 'Bcc' : Email.bcc : Email.bccCount);
    if Email.toCount + Email.ccCount = 0;
      Fail('there is no To or Cc address.  Bcc addresses alone can''t be sent: +
            put your own address in TOADDR');
    endif;
    Email.fromAddr = OneAddress(fromIn : 'From');
    if Email.fromAddr = '';
      Email.fromAddr = '*SYSDFT';
    endif;
    Email.replyTo = OneAddress(replyIn : 'Reply-to');
    Email.subject = %trim(subject);
    if Email.subject = '';
      Fail('SUBJECT is missing');
    endif;
    Email.html = msgType = '*HTML';

    PurgeOldWork();
    MakeWorkDir();
    AddSpooledFiles(splfIn);
    AddAttachments(attachIn);
    BuildMessage(msg : %trim(msgStmf));
  on-error;
    // Fail has already sent the escape message, unless this is something else
    Fail('it ended with ' + Status.exceptionId + ' before the email was sent; see the job log');
  endmon;

  // Send it
  clear Result;
  monitor;
    Backend(Email : Result);
  on-error;
    Result.sent = *off;
    Result.note = 'the back end ' + %trim(BackendName) + ' could not be called or ended with ' +
                  Status.exceptionId + '.  Check that it exists, or pick another with SNDEMLCFG';
  endmon;
  if not Result.sent;
    if Result.note = '';
      Result.note = 'the back end ' + %trim(BackendName) + ' did not send it';
    endif;
    Fail(Result.note);
  endif;

  if dltSplf = '*YES';
    for i = 1 to SentCount;
      problem = SndEmlRun('DLTSPLF FILE(' + %trim(Sent(i).file) + ') JOB(' + Sent(i).job +
                          ') SPLNBR(' + %char(Sent(i).number) + ')');
      if problem <> '';
        SendMessage('*DIAG' : 'SNDEML: spooled file ' + %trim(Sent(i).file) + ' was sent but not +
                    deleted: ' + problem);
      endif;
    endfor;
  endif;
  if not Result.keepFiles;
    RemoveWorkDir();
  endif;

  done = 'SNDEML: "' + Email.subject + '" sent by ' + backendShort + ' to ' +
         %char(Email.toCount + Email.ccCount + Email.bccCount) + ' address(es), with ' +
         %char(Email.fileCount) + ' file(s).';
  if Result.note <> '';
    done += ' ' + Result.note;
  endif;
  SendMessage('*COMP' : done);
end-proc;

// The back end: the one SERVICE names, else the one in data area SNDEMLPGM,
// both in this program's library, so a test copy uses its own.
dcl-proc ChooseBackend;
  dcl-pi *n char(21);
    service char(10) const;
  end-pi;

  dcl-s name char(10);
  dcl-s library char(10);
  dcl-s area char(10) inz(SETTING);
  dcl-s problem varchar(512);

  library = Status.library;
  select;
    when service = '*CURL';
      name = 'SNDEMLCRL';
    when service = '*RJS';
      name = 'SNDEMLRJS';
    when service = '*KEYESMAIL';
      name = 'SNDEMLKM';
    when service = '*GUMBO';
      name = 'SNDEMLGM';
    other;
      exec sql
        select cast(DATA_AREA_VALUE as char(10)) into :name
          from table(QSYS2.DATA_AREA_INFO(DATA_AREA_NAME => :area,
                                          DATA_AREA_LIBRARY => :library));
      if sqlcode <> 0;
        name = DEFAULT_BACKEND;
        problem = SndEmlRun('CRTDTAARA DTAARA(' + %trim(library) + '/' + SETTING + ') TYPE(*CHAR) +
                            LEN(10) VALUE(' + DEFAULT_BACKEND + ') +
                            TEXT(''SNDEML back end program (set by SNDEMLCFG)'')');
        if problem = '';
          SendMessage('*INFO' : 'SNDEML: data area ' + %trim(library) + '/' + SETTING + ' was +
                      created naming ' + DEFAULT_BACKEND + ' (curl).  SNDEMLCFG changes it');
        else;
          SendMessage('*DIAG' : 'SNDEML: data area ' + %trim(library) + '/' + SETTING + ' is +
                      missing and could not be created (' + problem + '), so ' +
                      DEFAULT_BACKEND + ' (curl) is used');
        endif;
      elseif name = '';
        name = DEFAULT_BACKEND;
      endif;
  endsl;
  return %trim(library) + '/' + %trim(name);
end-proc;

dcl-proc AddAddresses;
  dcl-pi *n;
    parm likeds(AddressParm);
    kind varchar(10) const;
    list varchar(256) dim(SNDEML_MAX_ADDRESSES);
    count int(10);
  end-pi;

  dcl-s i int(10);
  dcl-s address varchar(256);

  count = 0;
  for i = 1 to %min(parm.count : SNDEML_MAX_ADDRESSES);
    address = %trim(parm.address(i));
    if address = '' or address = '*NONE';
      iter;
    endif;
    if IsCurrent(address);
      address = CurrentAddress();
    endif;
    CheckAddress(address : kind);
    count += 1;
    list(count) = address;
  endfor;
end-proc;

// FROMADDR or REPLYTO: '' for *NONE, *SYSDFT kept as it is
dcl-proc OneAddress;
  dcl-pi *n varchar(256);
    parm char(256) const;
    kind varchar(10) const;
  end-pi;

  dcl-s address varchar(256);

  address = %trim(parm);
  if address = '' or address = '*NONE' or address = '*SYSDFT';
    return address;
  endif;
  if IsCurrent(address);
    address = CurrentAddress();
  endif;
  CheckAddress(address : kind);
  return address;
end-proc;

dcl-proc CurrentAddress;
  dcl-pi *n varchar(256) end-pi;

  dcl-s address char(50);

  address = '';
  AddressProgram = %trim(Status.library) + '/GETEMLB1';
  monitor;
    GetEmailAddress(address);
  on-error;
    address = '';
  endmon;
  if address = '';
    Fail('*CURRENT: no email address was found for user ' + %trim(Status.currentUser) +
         ' (command GETEML found none)');
  endif;
  return %trim(address);
end-proc;

// "Name <address>" is allowed: the part in < > is checked.
dcl-proc CheckAddress;
  dcl-pi *n;
    address varchar(256) const;
    kind varchar(10) const;
  end-pi;

  dcl-s bare varchar(256);
  dcl-s openAt int(10);
  dcl-s closeAt int(10);
  dcl-s problem varchar(50);

  bare = address;
  openAt = %scan('<' : address);
  if openAt > 0;
    closeAt = %scan('>' : address : openAt);
    if closeAt <= openAt + 1;
      Fail(kind + ' address "' + address + '" has a < without a > after it');
    endif;
    bare = %trim(%subst(address : openAt + 1 : closeAt - openAt - 1));
  endif;
  if %len(bare) > 100;
    Fail(kind + ' address "' + address + '" is over 100 characters');
  endif;
  problem = %trim(#$VEML2(bare));
  if problem <> '';
    Fail(kind + ' address "' + address + '" is not valid: ' + problem);
  endif;
end-proc;

// A private directory for this send: /tmp/sndeml/<job number>-<timestamp>
dcl-proc MakeWorkDir;
  dcl-s problem varchar(512);

  if access(WORK_ROOT : 0) <> 0;
    SndEmlRun('MKDIR DIR(''' + WORK_ROOT + ''') DTAAUT(*RWX) OBJAUT(*NONE)');
  endif;
  WorkDir = WORK_ROOT + '/' + Status.jobNumber + '-' + %char(%timestamp() : *iso0);
  problem = SndEmlRun('MKDIR DIR(''' + WorkDir + ''') DTAAUT(*EXCLUDE) OBJAUT(*NONE)');
  if problem <> '';
    WorkDir = '';
    Fail('the work directory under ' + WORK_ROOT + ' could not be made (' + problem + ')');
  endif;
  Email.workDir = WorkDir;
end-proc;

dcl-proc RemoveWorkDir;
  if WorkDir <> '';
    SndEmlRun('RMVDIR DIR(''' + WorkDir + ''') SUBTREE(*ALL)');
    WorkDir = '';
  endif;
  if WorkFileMade;
    SndEmlRun('DLTF FILE(QTEMP/' + WORK_FILE + ')');
    WorkFileMade = *off;
  endif;
end-proc;

// Work directories a back end kept (KeepFiles) go after KEEP_DAYS days.
// Only this user's can be removed; anything that fails is left.
dcl-proc PurgeOldWork;
  dcl-s path varchar(256);
  dcl-s root varchar(256) inz(WORK_ROOT);
  exec sql declare :path, :root variable ccsid 37;

  if access(WORK_ROOT : 0) <> 0;
    return;
  endif;
  exec sql declare OldWork cursor for
    // CCSID 37: a job with CCSID 65535 cannot take PATH_NAME's Unicode (SQL0332)
    select cast(PATH_NAME as varchar(256) ccsid 37)
      from table(QSYS2.IFS_OBJECT_STATISTICS(START_PATH_NAME => :root,
                                             SUBTREE_DIRECTORIES => 'NO',
                                             OBJECT_TYPE_LIST => '*DIR')) x
     where PATH_NAME <> :root
       and OBJECT_OWNER = :Status.currentUser
       and CREATE_TIMESTAMP < current timestamp - 7 days;
  exec sql open OldWork;
  dow sqlcode = 0;
    exec sql fetch OldWork into :path;
    if sqlcode <> 0;
      leave;
    endif;
    SndEmlRun('RMVDIR DIR(' + SndEmlQuoted(path) + ') SUBTREE(*ALL)');
  enddo;
  exec sql close OldWork;
end-proc;

dcl-proc AddSpooledFiles;
  dcl-pi *n;
    parm likeds(ListParm);
  end-pi;

  dcl-s entryPtr pointer;
  dcl-ds entry likeds(SpooledEntry) based(entryPtr);
  dcl-s i int(10);
  dcl-s job varchar(28);
  dcl-s name varchar(128);
  dcl-s dir varchar(256);
  dcl-s path varchar(256);
  dcl-s problem varchar(512);
  dcl-s qualified char(26);

  ReportText_len = 0;
  if parm.count < 1 or parm.count > MAX_SPOOLED;
    return;
  endif;
  for i = 1 to parm.count;
    entryPtr = %addr(parm) + parm.offset(i);
    if entry.elements < 1 or entry.file = '*NONE' or entry.file = '';
      leave;
    endif;

    // Which spooled file, exactly (* and *LAST resolved)
    qualified = QualifiedJob(entry.job);
    if qualified = '';
      Fail('spooled file ' + %trim(entry.file) + ': the job, ' + %trim(entry.job) + ', must be * +
            (this job) or number/user/name, as 123456/QPGMR/MYJOB');
    endif;
    clear ApiErrorReturned;
    ApiErrorReturned.bytesProvided = %size(ApiErrorReturned);
    SpooledFileAttributes(Spla.all : %size(Spla.all) : 'SPLA0100' : qualified : '' : '' :
                          entry.file : entry.number : ApiErrorReturned);
    if ApiErrorReturned.bytesAvailable > 0;
      Fail('spooled file ' + %trim(entry.file) + ' was not found in ' + JobText(qualified) +
           ' (' + ApiErrorReturned.messageId + ')');
    endif;
    job = Spla.jobNumber + '/' + %trim(Spla.jobUser) + '/' + %trim(Spla.jobName);
    AddSent(Spla.file : job : Spla.number);

    // The name shown in the email
    name = %trim(entry.name);
    if name = '';
      name = %trim(Spla.file);
      if Spla.userData <> '';
        name += ' ' + %trim(Spla.userData);
      endif;
      name = %scanrpl('/' : '-' : %scanrpl('\' : '-' : %scanrpl('"' : '' : name)));
      if entry.sendAs = '*TXT';
        name += '.txt';
      else;
        name += '.pdf';
      endif;
    endif;
    CheckName(name : 'spooled file ' + %trim(entry.file));

    select;
      when entry.sendAs = '*PDF';
        dir = NewSubdirectory('s' + %char(i));
        path = dir + '/' + name;
        problem = SndEmlRun(%trim(Status.library) + '/SPLTOPDF FILE(' + %trim(Spla.file) + ') JOB(' +
                            job + ') SPLNBR(' + %char(Spla.number) + ') TOSTMF(' +
                            SndEmlQuoted(path) + ')');
        if problem <> '';
          Fail('spooled file ' + %trim(Spla.file) + ' could not be made into a PDF (' + problem + ')');
        endif;
        AddFile(path : name);
      when entry.sendAs = '*TXT';
        ReadReport(Spla.file : job : Spla.number);
        dir = NewSubdirectory('s' + %char(i));
        path = dir + '/' + name;
        WriteText(path);
        AddFile(path : name);
      other;   // *BODY
        ReadReport(Spla.file : job : Spla.number);
        if Email.html;
          Text_data = '<pre style="font-family: Consolas, ''Courier New'', monospace">' +
                      HtmlEscaped(%subst(Text_data : 1 : Text_len)) + '</pre>';
          Text_len = %len(%trimr(Text_data));
        endif;
        if ReportText_len > 0;
          Append(ReportText_data : ReportText_len : SNDEML_LF + SNDEML_LF);
        endif;
        Append(ReportText_data : ReportText_len : %subst(Text_data : 1 : Text_len));
    endsl;
  endfor;
end-proc;

// * or number/user/name, as QUSRSPLA wants it: name, user, number.
// '' when it is neither.
dcl-proc QualifiedJob;
  dcl-pi *n char(26);
    job char(28) const;
  end-pi;

  dcl-s first int(10);
  dcl-s second int(10);
  dcl-s number varchar(28);
  dcl-s user varchar(28);
  dcl-s name varchar(28);

  if %trim(job) = '*';
    return '*';
  endif;
  first = %scan('/' : job);
  if first = 0;
    return '';
  endif;
  second = %scan('/' : job : first + 1);
  if second = 0;
    return '';
  endif;
  number = %trim(%subst(job : 1 : first - 1));
  user = %trim(%subst(job : first + 1 : second - first - 1));
  name = %trim(%subst(job : second + 1));
  if %len(number) <> 6 or %check('0123456789' : number) > 0 or user = '' or %len(user) > 10
     or name = '' or %len(name) > 10;
    return '';
  endif;
  return name + %subst('          ' : 1 : 10 - %len(name)) +
         user + %subst('          ' : 1 : 10 - %len(user)) + number;
end-proc;

// Remember a spooled file for DLTSPLF(*YES), once, even if it is listed
// twice (as *PDF and *TXT, say).
dcl-proc AddSent;
  dcl-pi *n;
    file char(10) const;
    job varchar(28) const;
    number int(10) const;
  end-pi;

  dcl-s i int(10);

  for i = 1 to SentCount;
    if Sent(i).file = file and Sent(i).job = job and Sent(i).number = number;
      return;
    endif;
  endfor;
  SentCount += 1;
  Sent(SentCount).file = file;
  Sent(SentCount).job = job;
  Sent(SentCount).number = number;
end-proc;

dcl-proc JobText;
  dcl-pi *n varchar(40);
    job char(26) const;
  end-pi;

  if %subst(job : 1 : 1) = '*';
    return 'this job';
  endif;
  return 'job ' + %subst(job : 21 : 6) + '/' + %trim(%subst(job : 11 : 10)) + '/' +
         %trim(%subst(job : 1 : 10));
end-proc;

// The report's lines, trailing blanks cut, one per line, into Text.
dcl-proc ReadReport;
  dcl-pi *n;
    file char(10) const;
    job varchar(28) const;
    number int(10) const;
  end-pi;

  dcl-s problem varchar(512);
  dcl-s line varchar(378);
  dcl-s query varchar(200);

  if not WorkFileMade;
    SndEmlRun('DLTF FILE(QTEMP/' + WORK_FILE + ')');
    problem = SndEmlRun('CRTPF FILE(QTEMP/' + WORK_FILE + ') RCDLEN(378) SIZE(*NOMAX)');
    if problem <> '';
      Fail('the work file QTEMP/' + WORK_FILE + ' could not be made (' + problem + ')');
    endif;
    WorkFileMade = *on;
  endif;
  problem = SndEmlRun('CPYSPLF FILE(' + %trim(file) + ') TOFILE(QTEMP/' + WORK_FILE + ') JOB(' +
                      job + ') SPLNBR(' + %char(number) + ') MBROPT(*REPLACE) CTLCHAR(*NONE)');
  if problem <> '';
    Fail('spooled file ' + %trim(file) + ' could not be copied as text (' + problem + ').  An +
          *AFPDS report can only be sent as *PDF');
  endif;

  Text_len = 0;
  query = 'select cast(rtrim(' + WORK_FILE + ') as varchar(378)) from QTEMP.' + WORK_FILE +
          ' x order by rrn(x)';
  exec sql prepare ReportQuery from :query;
  exec sql declare Report cursor for ReportQuery;
  exec sql open Report;
  dow sqlcode = 0;
    exec sql fetch Report into :line;
    if sqlcode <> 0;
      leave;
    endif;
    if Text_len > 0;
      Append(Text_data : Text_len : SNDEML_LF);
    endif;
    Append(Text_data : Text_len : line);
  enddo;
  exec sql close Report;
end-proc;

// Text, with CR LF line ends, to a UTF-8 stream file
dcl-proc WriteText;
  dcl-pi *n;
    path varchar(256) const;
  end-pi;

  dcl-s p varchar(256);
  exec sql declare :p variable ccsid 37;

  p = path;
  Text_data = %scanrpl(SNDEML_LF : CRLF : %subst(Text_data : 1 : Text_len));
  Text_len = %len(%trimr(Text_data));
  exec sql call QSYS2.IFS_WRITE_UTF8(PATH_NAME => :p, LINE => :Text,
                                      OVERWRITE => 'REPLACE', END_OF_LINE => 'NONE');
  if sqlcode < 0;
    Fail('could not write ' + path + ' (SQL' + %char(sqlcode) + ')');
  endif;
end-proc;

dcl-proc AddAttachments;
  dcl-pi *n;
    parm likeds(ListParm);
  end-pi;

  dcl-s entryPtr pointer;
  dcl-ds entry likeds(AttachEntry) based(entryPtr);
  dcl-s i int(10);
  dcl-s path varchar(1024);
  dcl-s name varchar(1024);
  dcl-s copy varchar(256);
  dcl-s problem varchar(512);

  if parm.count < 1 or parm.count > MAX_ATTACH;
    return;
  endif;
  for i = 1 to parm.count;
    entryPtr = %addr(parm) + parm.offset(i);
    if entry.elements < 1;
      leave;
    endif;
    path = %trim(entry.path);
    if path = '' or path = '*NONE';
      iter;
    endif;
    if access(path : R_OK) <> 0;
      Fail('attachment ' + path + ' was not found, or user ' + %trim(Status.currentUser) +
           ' can''t read it');
    endif;
    name = %trim(entry.name);
    if name = '';
      name = FileNameOf(path);
    endif;
    CheckName(name : 'attachment ' + path);

    // A short path ending in the name to show, as every back end needs
    if %len(path) <= 256 and FileNameOf(path) = name;
      AddFile(path : name);
    else;
      copy = NewSubdirectory('a' + %char(i)) + '/' + name;
      problem = SndEmlRun('CPY OBJ(' + SndEmlQuoted(path) + ') TOOBJ(' + SndEmlQuoted(copy) + ')');
      if problem <> '';
        Fail('attachment ' + path + ' could not be copied to ' + copy + ' (' + problem + ')');
      endif;
      AddFile(copy : name);
    endif;
  endfor;
end-proc;

dcl-proc FileNameOf;
  dcl-pi *n varchar(1024);
    path varchar(1024) const;
  end-pi;

  dcl-s slash int(10);

  slash = %scanr('/' : path);
  if slash = 0;
    return path;
  endif;
  return %subst(path : slash + 1);
end-proc;

dcl-proc CheckName;
  dcl-pi *n;
    name varchar(1024) const;
    what varchar(1100) const;
  end-pi;

  if %len(name) > 128;
    Fail(what + ': the name to show, ' + name + ', is over 128 characters');
  endif;
  if %scan('"' : name) > 0 or %scan('\' : name) > 0 or %scan('/' : name) > 0;
    Fail(what + ': the name to show, ' + name + ', can''t hold " \ or /');
  endif;
end-proc;

dcl-proc NewSubdirectory;
  dcl-pi *n varchar(256);
    name varchar(10) const;
  end-pi;

  dcl-s dir varchar(256);
  dcl-s problem varchar(512);

  dir = WorkDir + '/' + name;
  problem = SndEmlRun('MKDIR DIR(' + SndEmlQuoted(dir) + ')');
  if problem <> '';
    Fail('could not make ' + dir + ' (' + problem + ')');
  endif;
  return dir;
end-proc;

dcl-proc AddFile;
  dcl-pi *n;
    path varchar(256) const;
    name varchar(128) const;
  end-pi;

  if Email.fileCount >= SNDEML_MAX_FILES;
    Fail('more than ' + %char(SNDEML_MAX_FILES) + ' files');
  endif;
  Email.fileCount += 1;
  Email.filePath(Email.fileCount) = path;
  Email.fileName(Email.fileCount) = name;
end-proc;

// The message: MSG, then MSGSTMF, then any *BODY reports.  With only MSGSTMF
// the back end is given that file itself; otherwise a UTF-8 file is written.
dcl-proc BuildMessage;
  dcl-pi *n;
    msg varchar(5000) const;
    msgStmf varchar(5000) const;
  end-pi;

  dcl-s path varchar(256);
  exec sql declare :path variable ccsid 37;

  Text_len = 0;
  if %trimr(msg) <> '';
    Append(Text_data : Text_len : %scanrpl('\n' : SNDEML_LF : %trimr(msg)));
  endif;
  if msgStmf <> '';
    if Text_len > 0 and Email.html;
      Append(Text_data : Text_len : '<br><br>' + SNDEML_LF);
    elseif Text_len > 0;
      Append(Text_data : Text_len : SNDEML_LF + SNDEML_LF);
    endif;
    ReadStream(msgStmf);
  endif;

  if msgStmf <> '' and %trimr(msg) = '' and ReportText_len = 0;
    Email.messagePath = msgStmf;
  else;
    if ReportText_len > 0;
      if Text_len > 0;
        Append(Text_data : Text_len : SNDEML_LF + SNDEML_LF);
      endif;
      Append(Text_data : Text_len : %subst(ReportText_data : 1 : ReportText_len));
    endif;
    if Text_len > 0;
      path = WorkDir + '/message.txt';
      if Email.html;
        path = WorkDir + '/message.html';
      endif;
      Email.messageLength = Text_len;
      Email.message = %subst(Text_data : 1 : %min(Text_len : 5000));
      exec sql call QSYS2.IFS_WRITE_UTF8(PATH_NAME => :path, LINE => :Text,
                                          OVERWRITE => 'REPLACE', END_OF_LINE => 'NONE');
      if sqlcode < 0;
        Fail('could not write the message to ' + path + ' (SQL' + %char(sqlcode) + ')');
      endif;
      Email.messagePath = path;
      return;
    endif;
  endif;
  Email.messageLength = Text_len;
  Email.message = %subst(Text_data : 1 : %min(Text_len : 5000));
end-proc;

// A stream file, converted from its own CCSID to the job's, added to Text.
dcl-proc ReadStream;
  dcl-pi *n;
    path varchar(5000) const;
  end-pi;

  dcl-s fd int(10);
  dcl-s got int(10);

  fd = openFile(path : O_RDONLY + O_TEXTDATA + O_CCSID : 0 : 0);
  if fd < 0;
    Fail('MSGSTMF ' + path + ' was not found, or user ' + %trim(Status.currentUser) +
         ' can''t read it');
  endif;
  dou got <= 0 or Text_len >= MAX_TEXT;
    got = readFile(fd : %addr(Text_data) + Text_len : MAX_TEXT - Text_len);
    if got > 0;
      Text_len += got;
    endif;
  enddo;
  closeFile(fd);
  if Text_len >= MAX_TEXT;
    Fail('MSGSTMF ' + path + ' is over ' + %char(MAX_TEXT) + ' characters');
  endif;
  // Windows line ends: keep only the line feed
  Text_data = %scanrpl(x'0D' : '' : %subst(Text_data : 1 : Text_len));
  Text_len = %len(%trimr(Text_data));
end-proc;

dcl-proc Append;
  dcl-pi *n;
    buffer char(2000000);
    length uns(10);
    more varchar(2000000) const;
  end-pi;

  if length + %len(more) > MAX_TEXT;
    Fail('the message and reports are over ' + %char(MAX_TEXT) + ' characters.  Send long +
          reports as attachments');
  endif;
  %subst(buffer : length + 1 : %len(more)) = more;
  length += %len(more);
end-proc;

dcl-proc HtmlEscaped;
  dcl-pi *n varchar(2000000);
    text varchar(2000000) const;
  end-pi;

  return %scanrpl('>' : '&gt;' : %scanrpl('<' : '&lt;' : %scanrpl('&' : '&amp;' : text)));
end-proc;

dcl-proc Fail;
  dcl-pi *n;
    problem varchar(3000) const;
  end-pi;

  dcl-s text varchar(3000);

  RemoveWorkDir();
  // CPF9898 adds a period of its own
  text = %trimr(problem);
  if %len(text) > 0 and %subst(text : %len(text) : 1) = '.';
    text = %subst(text : 1 : %len(text) - 1);
  endif;
  SendMessage('*ESCAPE' : 'SNDEML: ' + text);
end-proc;

dcl-proc SendMessage;
  dcl-pi *n;
    messageType char(10) const;
    text varchar(3000) const;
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

// *CURRENT in any case (a quoted '*current' reaches the program as typed)
dcl-proc IsCurrent;
  dcl-pi *n ind;
    address varchar(256) const;
  end-pi;
  return %xlate('abcdefghijklmnopqrstuvwxyz' : 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' : %trim(address))
         = '*CURRENT';
end-proc;
