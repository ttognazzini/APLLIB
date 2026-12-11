**free
// SNDCRLB1 - Send an email with PASE curl.
//             The program behind command APLLIB/SNDCURLEML.
//
// It writes the message body and a curl config file into a private
// directory under /tmp, runs curl, and deletes them again, sent or not.
// curl builds the MIME message itself: the body is the first part and each
// attachment is another part that curl base64 encodes (encoder=base64), so
// there is no base64 code here.
//
// Settings: table CRLPRM, one row per system plus a *DEFAULT row, kept with
// command CRLPRM.  The row for this system is used, else *DEFAULT, else the
// built-in settings: port 25, no sign-in, no encryption, any domain, the
// server and From address passed on the command.  Without sign-in the mail
// server must trust this system by its IP address.  A sign-in password or
// client secret is kept in validation list CRLVLDL, read by CRLPRMB2.
//
// Log: every call writes a row in CRLLOG (sent, refused, blocked or failed)
// and the SMTP conversation goes to CRLLGD, with the sign-in lines hidden.
// When the parameters say so, copies of the body and attachments are kept
// under the copy path, in a directory named after the log id, for resend.
// Logging and copies never stop an email: if they fail, it is still sent.
//
// The tables are found in this program's own library, else in the library
// list.  QTEMP aliases point at them, so a copy of this program elsewhere
// (BACKUPS during the WINCHTST refresh) still sends, just with nothing
// logged, when there are no tables.  Uses nothing from APLLIB's service
// programs, so it still works while APLLIB is being restored.
//
// Ends with escape message CPF9898 saying what to do when it can't send, and
// completion message CPF9897 when it has.
//
// The message is MSG (5000 characters at most, \n for a new line) or the
// file named in MSGSTMF, which has no limit of its own.
//
// Up to 300 To, 300 Cc and 300 Bcc addresses.  Bcc addresses go only to
// the mail server (mail-rcpt), never in a header, so no one sees them; the
// log (CRLLGI) is the only place they are kept.  A To or Cc header longer
// than one line is folded, so no header line is over 998 characters.  Up to
// 50 attachments, each sent under the name given for it, else its own.
//
// 2026-12-07  New.  Written for BACKUPS/RSTBKUB1's help desk ticket.
// 2026-12-08  MSGSTMF: the message from a file, for one over 5000 characters.
// 2026-12-08  Settings from table CRLPRM instead of environment variables.
//             Log (CRLLOG/CRLLGD), Message-ID header, copies for resend,
//             sign-in (LOGIN, PLAIN, OAuth 2.0) and STARTTLS/TLS.
// 2026-12-09  RESENDOF: the log id this email resends (history, CRLLOGD4),
//             kept in the log row's Original Log Id.
// 2026-12-09  For SNDEML (ticket 4403, C:\Web Dev\SNDEML\SNDCURLEML-
//             CHANGES.md): 300 addresses a list, BCCADDR, REPLYTO, MSGSTMF
//             to 5000, ATTACH 50 with a shown name; folded To/Cc headers;
//             the config written in pieces; every address and attachment in
//             log table CRLLGI; copies kept under the shown names.

ctl-opt main(Main) dftactgrp(*no) actgrp(*new) bnddir('QC2LE')
        option(*srcstmt : *nodebugio);

dcl-c CURL '/QOpenSys/pkgs/bin/curl';
dcl-c SYSTEM_DEFAULT '*SYSDFT';
dcl-c DEFAULT_ROW '*DEFAULT';
dcl-c NEW_LINE_MARK '\n';
dcl-c CRLF x'0D25';
dcl-c LF x'25';
dcl-c MAX_LOG_LINES 5000;
dcl-c MEGABYTE 1048576;
dcl-c MAX_ADDRESSES 300; // TOADDR, CCADDR and BCCADDR each
dcl-c MAX_ATTACHMENTS 50;
dcl-c FOLD_AT 900; // a header line is folded before it passes this (RFC 5322: 998)
dcl-c CONFIG_PIECE 12000; // the config is written in pieces this size

// access() modes
dcl-c X_OK 1;
dcl-c R_OK 4;

// Email status, as in dictionary field EMLSTS
dcl-c STATUS_SENDING 'S';
dcl-c STATUS_ACCEPTED 'A';
dcl-c STATUS_REFUSED 'R';
dcl-c STATUS_BLOCKED 'B';
dcl-c STATUS_ERROR 'E';

// The address lists as the command passes them: a count, then the entries.
dcl-ds AddressList qualified template;
  count int(5);
  address char(256) dim(MAX_ADDRESSES);
end-ds;

// ATTACH as the command passes it: a count, then each entry's offset from
// the start of the parameter; each entry is its element count, the path
// (VARY) and the name shown.  *NONE comes as a count that isn't 1-50.
dcl-ds AttachParm qualified template;
  count int(5);
  offset int(5) dim(MAX_ATTACHMENTS);
end-ds;
dcl-ds AttachEntry qualified template;
  elements int(5);
  path varchar(512);
  name char(128);
end-ds;

// The attachments, from ATTACH (ReadAttachments).
dcl-ds Attach qualified;
  count int(10);
  path varchar(512) dim(MAX_ATTACHMENTS);
  name varchar(128) dim(MAX_ATTACHMENTS);
end-ds;

dcl-pr access int(10) extproc('access');
  path pointer value options(*string);
  mode int(10) value;
end-pr;

dcl-pr unlink int(10) extproc('unlink');
  path pointer value options(*string);
end-pr;

dcl-pr rmdir int(10) extproc('rmdir');
  path pointer value options(*string);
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

// Reads the sign-in password or client secret (validation list CRLVLDL).
// Called by name in the tables' library.
dcl-pr GetSecret extpgm(SecretProgram);
  action char(10) const;
  system char(8) const;
  secret varchar(512);
  found char(1);
  message varchar(256);
end-pr;
dcl-s SecretProgram char(21);

dcl-ds Psds psds qualified;
  programName *proc;
  programLibrary char(10) pos(81);
  jobNumber char(6) pos(264);
end-ds;

// This system's settings, from CRLPRM or built in (LoadSettings).
dcl-ds Setting qualified;
  sysNme char(8);
  frmEml varchar(100);
  frmNme varchar(30);
  emlSvr varchar(100);
  emlPor packed(5);
  emlSec char(10);
  vfyCer char(1);
  cerPth varchar(256);
  sgnMtd char(10);
  sgnUsr varchar(100);
  tknUrl varchar(256);
  oauClt varchar(100);
  oauScp varchar(256);
  alwDmn varchar(512);
  cpyEml char(1);
  cpyMax packed(5);
  cpyPth varchar(256);
end-ds;

// Where the tables are; '' when there are none (nothing is logged).
dcl-s TableLibrary varchar(10);

// The log row for this email, 0 when there isn't one.
dcl-s LogId int(20);
dcl-s ResendOfId int(20); // the log id this email resends, 0 when it is new

// This email's results, written to the log at the end.
dcl-s EmailStatus char(1) inz(STATUS_BLOCKED);
dcl-s CurlCode int(10);
dcl-s ServerReply varchar(512);
dcl-s MessageId varchar(256);
dcl-s EmailSize packed(11);
dcl-s CopyPath varchar(256);
dcl-s CopyNote varchar(256);
dcl-s UsedServer varchar(100);
dcl-s UsedPort packed(5);

// This run's private directory and its files, deleted at the end.
dcl-s WorkDir varchar(64);
dcl-s BodyPath varchar(80);
dcl-s ConfigPath varchar(80);
dcl-s TracePath varchar(80);
dcl-s ExitPath varchar(80);
dcl-s TokenPath varchar(80);

dcl-s SentCount int(10);

// The curl config, written to ConfigPath in pieces (ConfigAdd, ConfigEnd).
dcl-s ConfigText varchar(16000);
dcl-s ConfigStarted ind;
dcl-s ConfigFailed ind;

// The message of the last CL command that failed (RunCommand).
dcl-s CommandError varchar(256);

exec sql set option commit = *none, naming = *sql, closqlcsr = *endmod;


dcl-proc Main;
  dcl-pi *n;
    toList likeds(AddressList);
    subject char(256);
    ccList likeds(AddressList);
    bccList likeds(AddressList);
    message varchar(5000);
    messageFile varchar(5000);
    messageType char(5);
    attachIn likeds(AttachParm);
    fromAddress char(100);
    replyTo char(256);
    mailServer char(100);
    resendOf packed(15:0);
  end-pi;

  dcl-s problem varchar(512);
  dcl-s text varchar(600);

  ResendOfId = resendOf;
  ReadAttachments(attachIn);
  FindTables();
  LoadSettings();
  LogStart(toList : ccList : bccList : %trim(subject) : message :
           %trim(messageFile) : messageType : %trim(fromAddress) :
           %trim(replyTo));

  problem = SendEmail(toList : ccList : bccList : %trim(subject) : message :
                      %trim(messageFile) : messageType : %trim(fromAddress) :
                      %trim(replyTo) : %trim(mailServer));

  LogEnd(problem);
  DeleteTempFiles();

  if problem <> '';
    // CPF9898 ends its text with a period of its own
    text = 'SNDCURLEML: ' + problem + LogNote();
    if %subst(text : %len(text) : 1) = '.';
      text = %subst(text : 1 : %len(text) - 1);
    endif;
    SendMessage('*ESCAPE' : text);
  else;
    SendMessage('*COMP' : 'Email "' + %trim(subject) + '" sent to ' +
                %char(SentCount) + ' address(es).' + LogNote());
  endif;
end-proc;


// Send the email.  Returns '' when it was sent, else what went wrong and
// what to do about it.  EmailStatus says which: blocked before curl ran,
// refused by the mail server, or an error.
dcl-proc SendEmail;
  dcl-pi *n varchar(512);
    toList likeds(AddressList) const;
    ccList likeds(AddressList) const;
    bccList likeds(AddressList) const;
    subject varchar(256) const;
    message varchar(5000) const;
    messageFile varchar(5000) const;
    messageType char(5) const;
    fromParm varchar(100) const;
    replyTo varchar(256) const;
    serverParm varchar(100) const;
  end-pi;

  dcl-s system varchar(18);
  dcl-s fromAddress varchar(100);
  dcl-s mailServer varchar(100);
  dcl-s port packed(5);
  dcl-s recipient varchar(256) dim(900);
  dcl-s recipients int(10);
  dcl-s toHeader varchar(90000);
  dcl-s ccHeader varchar(90000);
  dcl-s toLine int(10);
  dcl-s ccLine int(10);
  dcl-s address varchar(256);
  dcl-s path varchar(512);
  dcl-s name varchar(128);
  dcl-s problem varchar(512);
  dcl-s body varchar(5000);
  dcl-s mailDate varchar(40);
  dcl-s secret varchar(512);
  dcl-s token varchar(4096);
  dcl-s exitText varchar(20);
  dcl-s errorText varchar(400);
  dcl-s i int(10);

  exec sql values current server into :system;

  // curl is an IBM i open source package; it may not be installed.
  if access(CURL : X_OK) <> 0;
    return 'curl is not installed on ' + system + ' (' + CURL + ' was not +
           found), so the email was not sent. Install package curl with ACS +
           Tools > Open Source Package Management, then send it again.';
  endif;

  // The From address and mail server: the command's, or this system's.
  fromAddress = fromParm;
  if fromAddress = SYSTEM_DEFAULT;
    fromAddress = Setting.frmEml;
    if fromAddress = '';
      return NotSetUp(system : 'From address' : 'FROMADDR');
    endif;
  endif;
  mailServer = serverParm;
  if mailServer = SYSTEM_DEFAULT;
    mailServer = Setting.emlSvr;
    if mailServer = '';
      return NotSetUp(system : 'mail server' : 'SMTPHOST');
    endif;
  endif;
  port = Setting.emlPor;
  if port = 0;
    select;
      when Setting.emlSec = '*TLS';
        port = 465;
      when Setting.emlSec = '*STARTTLS';
        port = 587;
      other;
        port = 25;
    endsl;
  endif;

  UsedServer = mailServer;
  UsedPort = port;

  // The addresses.
  problem = CheckAddress(fromAddress : 'From');
  if problem <> '';
    return problem;
  endif;
  if %scan('.' : mailServer) = 0
     or %check('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+
                0123456789.-' : mailServer) > 0;
    return 'Mail server "' + mailServer + '" is not a server name.';
  endif;

  for i = 1 to toList.count;
    address = %trim(toList.address(i));
    if address <> '';
      problem = CheckAddress(address : 'To');
      if problem <> '';
        return problem;
      endif;
      recipients += 1;
      recipient(recipients) = address;
      FoldedAdd(toHeader : toLine : address : 4);
    endif;
  endfor;
  for i = 1 to ccList.count;
    address = %trim(ccList.address(i));
    if address <> '';
      problem = CheckAddress(address : 'Cc');
      if problem <> '';
        return problem;
      endif;
      recipients += 1;
      recipient(recipients) = address;
      FoldedAdd(ccHeader : ccLine : address : 4);
    endif;
  endfor;
  // Bcc: to the mail server only, never in a header
  for i = 1 to bccList.count;
    address = %trim(bccList.address(i));
    if address <> '';
      problem = CheckAddress(address : 'Bcc');
      if problem <> '';
        return problem;
      endif;
      recipients += 1;
      recipient(recipients) = address;
    endif;
  endfor;
  if toHeader = '';
    return 'There is no To address, so the email was not sent.';
  endif;
  if replyTo <> '';
    problem = CheckAddress(replyTo : 'Reply-To');
    if problem <> '';
      return problem;
    endif;
  endif;

  // The domains this system may email; none listed means any domain.
  if Setting.alwDmn <> '' and %upper(Setting.alwDmn) <> '*ANY';
    for i = 1 to recipients;
      if not AllowedAddress(recipient(i) : Setting.alwDmn);
        return system + ' may email only ' + Setting.alwDmn + ' (Allowed +
               Domains, command CRLPRM), so nothing was sent: ' +
               recipient(i) + ' is outside it.';
      endif;
    endfor;
  endif;

  // The message comes from MSG or from MSGSTMF, not both.
  if messageFile <> '';
    if %trim(message) <> '';
      return 'Give the message in MSG or in MSGSTMF, not both. Nothing was +
             sent.';
    endif;
    if access(messageFile : R_OK) <> 0;
      return 'Message file ' + messageFile + ' was not found, or this job''s +
             user can''t read it. Check it with WRKLNK, then send again.';
    endif;
  endif;

  // The attachments must be there, readable, and safe to name to curl.  The
  // name shown is also the copy's file name, so it can't hold a /.
  for i = 1 to Attach.count;
    path = Attach.path(i);
    name = Attach.name(i);
    if %scan('"' : path) > 0 or %scan('\' : path) > 0;
      return 'Attachment ' + path + ' has a " or \ in its name. Rename it +
             or copy it to a plain name, then send again.';
    endif;
    if %scan('"' : name) > 0 or %scan('\' : name) > 0
       or %scan('/' : name) > 0;
      return 'Attachment name "' + name + '" has a ", \ or / in it. Give +
             a plain name, then send again.';
    endif;
    if access(path : R_OK) <> 0;
      return 'Attachment ' + path + ' was not found, or this job''s user +
             can''t read it. Check it with WRKLNK, then send again.';
    endif;
    EmailSize += FileSize(path);
  endfor;

  // The sign-in password or client secret.
  if Setting.sgnMtd in %list('*LOGIN' : '*PLAIN' : '*OAUTH2');
    problem = ReadSecret(secret);
    if problem <> '';
      return problem;
    endif;
  endif;

  // This run's private directory: job number and time, so two runs never
  // share, and no other user can read it (the config may hold a password).
  WorkDir = '/tmp/sndcurleml_' + Psds.jobNumber + '_' +
            %char(%timestamp() : *iso0);
  if not RunCommand('MKDIR DIR(''' + WorkDir + ''') DTAAUT(*EXCLUDE) +
                     OBJAUT(*NONE)');
    problem = 'Work directory ' + WorkDir + ' could not be made (' +
              CommandError + '). Check that /tmp exists and has room.';
    WorkDir = '';
    return problem;
  endif;
  BodyPath = WorkDir + '/message.txt';
  if messageType = '*HTML';
    BodyPath = WorkDir + '/message.html';
  endif;
  ConfigPath = WorkDir + '/curl.cfg';
  TracePath = WorkDir + '/trace.txt';
  ExitPath = WorkDir + '/exit.txt';
  TokenPath = WorkDir + '/token.json';

  // The body as a UTF-8 file: a copy of MSGSTMF, or MSG with \n turned
  // into line breaks.
  if messageFile <> '';
    if not RunCommand('CPY OBJ(''' + %scanrpl('''' : '''''' : messageFile) +
                      ''') TOOBJ(''' + BodyPath + ''') TOCCSID(1208) +
                      DTAFMT(*TEXT) REPLACE(*YES)');
      return 'Message file ' + messageFile + ' could not be copied as text (' +
             CommandError + '). Check that it is a text file with the right +
             CCSID (DSPLNK, option 8).';
    endif;
  else;
    body = %trimr(message);
    if body = '';
      body = ' ';
    endif;
    body = %scanrpl(NEW_LINE_MARK : CRLF : body);
    exec sql call QSYS2.IFS_WRITE_UTF8(PATH_NAME => :BodyPath, LINE => :body,
                                       OVERWRITE => 'REPLACE',
                                       END_OF_LINE => 'NONE');
    if sqlcode < 0;
      return 'The message could not be written to ' + BodyPath + ' (' +
             SqlMessage() + '). Check that /tmp has room.';
    endif;
  endif;
  EmailSize += FileSize(BodyPath);

  // OAuth 2.0: get an access token for this email.
  if Setting.sgnMtd = '*OAUTH2';
    problem = GetToken(secret : token);
    if problem <> '';
      EmailStatus = STATUS_ERROR;
      return problem;
    endif;
  endif;

  // The Date header; if it can't be made, the mail server adds one.
  exec sql
    values varchar_format(current timestamp, 'Dy, DD Mon YYYY HH24:MI:SS') ||
           case when current timezone < 0 then ' -' else ' +' end ||
           lpad(varchar(int(abs(current timezone)) / 10000), 2, '0') ||
           lpad(varchar(mod(int(abs(current timezone)) / 100, 100)), 2, '0')
      into :mailDate;
  if sqlcode <> 0;
    mailDate = '';
  endif;

  // The Message-ID header: unique, and the same id is in the log, so the
  // email can be found in the recipient's mail server by it.
  MessageId = '<' + %char(%timestamp() : *iso0) + '.' + Psds.jobNumber + '.' +
              %char(LogId) + '.sndcurleml@' +
              %subst(fromAddress : %scan('@' : fromAddress) + 1) + '>';

  // The curl config file (curl -K).  Every value is in double quotes, with
  // \ and " escaped, so no text from the caller reaches the shell.  It is
  // written in pieces, since 900 recipients don't fit in one variable.
  ConfigStarted = *off;
  ConfigFailed = *off;
  if Setting.emlSec = '*TLS';
    ConfigAdd('url = "smtps://' + mailServer + ':' + %char(port) + '"');
  else;
    ConfigAdd('url = "smtp://' + mailServer + ':' + %char(port) + '"');
  endif;
  if Setting.emlSec = '*STARTTLS';
    ConfigAdd('ssl-reqd');
  endif;
  if Setting.emlSec <> '*NONE' and Setting.emlSec <> '';
    if Setting.vfyCer = 'N';
      ConfigAdd('insecure');
    endif;
    if Setting.cerPth <> '';
      ConfigAdd('cacert = "' + ConfigQuote(Setting.cerPth) + '"');
    endif;
  endif;
  select;
    when Setting.sgnMtd = '*LOGIN' or Setting.sgnMtd = '*PLAIN';
      ConfigAdd('user = "' + ConfigQuote(Setting.sgnUsr + ':' + secret) + '"');
      // %trim: sgnMtd is Char(10), and curl refuses "AUTH=LOGIN    " with exit 3 (12/09)
      ConfigAdd('login-options = "AUTH=' + %trim(%subst(Setting.sgnMtd : 2)) + '"');
    when Setting.sgnMtd = '*OAUTH2';
      ConfigAdd('user = "' + ConfigQuote(Setting.sgnUsr) + '"');
      ConfigAdd('oauth2-bearer = "' + ConfigQuote(token) + '"');
  endsl;
  clear secret;
  ConfigAdd('mail-from = "' + fromAddress + '"');
  for i = 1 to recipients;
    ConfigAdd('mail-rcpt = "' + recipient(i) + '"');
  endfor;
  if Setting.frmNme <> '' and fromAddress = Setting.frmEml;
    ConfigAdd('header = "From: ' + ConfigQuote(Setting.frmNme) + ' <' +
              fromAddress + '>"');
  else;
    ConfigAdd('header = "From: ' + fromAddress + '"');
  endif;
  // The addresses were checked (no " or \), and the folds are curl's \r\n
  ConfigAddLong('header = "To: ' : toHeader : '"');
  if ccHeader <> '';
    ConfigAddLong('header = "Cc: ' : ccHeader : '"');
  endif;
  if replyTo <> '';
    ConfigAdd('header = "Reply-To: ' + replyTo + '"');
  endif;
  ConfigAdd('header = "Subject: ' + ConfigQuote(subject) + '"');
  ConfigAdd('header = "Message-ID: ' + MessageId + '"');
  if mailDate <> '';
    ConfigAdd('header = "Date: ' + mailDate + '"');
  endif;
  if messageType = '*HTML';
    ConfigAdd('form = "=<' + BodyPath + ';type=text/html;' +
              'encoder=quoted-printable"');
  else;
    ConfigAdd('form = "=<' + BodyPath + ';type=text/plain;' +
              'encoder=quoted-printable"');
  endif;
  for i = 1 to Attach.count;
    if Attach.name(i) <> '';
      ConfigAdd('form = "=@\"' + Attach.path(i) + '\";filename=\"' +
                Attach.name(i) + '\";encoder=base64"');
    else;
      ConfigAdd('form = "=@\"' + Attach.path(i) + '\";encoder=base64"');
    endif;
  endfor;
  ConfigAdd('silent');
  ConfigAdd('show-error');
  ConfigAdd('verbose');
  ConfigAdd('connect-timeout = 30');
  ConfigAdd('max-time = 300');
  ConfigEnd();
  if ConfigFailed;
    return 'The curl settings could not be written to ' + ConfigPath + ' (' +
           SqlMessage() + '). Check that /tmp has room.';
  endif;

  // Keep copies for resend, when the parameters say so.
  KeepCopies();

  // Run curl.  The shell line holds only this program's own file names.
  // QIBM_MULTI_THREADED lets curl start the thread it looks up names with.
  // The conversation (verbose) goes to the trace file for the log.
  EmailStatus = STATUS_ERROR;
  if not RunCommand('QSH CMD(''export QIBM_MULTI_THREADED=Y; ' + CURL +
                    ' -K ' + ConfigPath + ' >/dev/null 2>' + TracePath +
                    '; echo $? >' + ExitPath + ''')');
    return 'curl could not be started (' + CommandError + ').';
  endif;
  unlink(ConfigPath);

  exec sql select trim(LINE) into :exitText
             from table(QSYS2.IFS_READ(PATH_NAME => :ExitPath))
            fetch first row only;
  if sqlcode <> 0;
    return 'curl ran but left no exit code in ' + ExitPath + ', so the +
           email may not have been sent. Check the job log.';
  endif;
  monitor;
    CurlCode = %int(exitText);
  on-error;
    CurlCode = -1;
  endmon;

  // The mail server's last reply before QUIT: its answer to the message.
  exec sql
    select substr(LINE, 3, 512) into :ServerReply
      from table(QSYS2.IFS_READ(PATH_NAME => :TracePath)) t
     where substr(LINE, 1, 2) = '< '
       and LINE_NUMBER < coalesce(
             (select min(LINE_NUMBER)
                from table(QSYS2.IFS_READ(PATH_NAME => :TracePath)) q
               where LINE like '> QUIT%'), 999999999)
     order by LINE_NUMBER desc
     fetch first row only;
  if sqlcode <> 0;
    ServerReply = '';
  endif;

  if CurlCode <> 0;
    exec sql
      select trim(LINE) into :errorText
        from table(QSYS2.IFS_READ(PATH_NAME => :TracePath)) t
       where LINE like 'curl: (%'
       fetch first row only;
    if sqlcode <> 0;
      errorText = '';
    endif;
    if %subst(ServerReply + ' ' : 1 : 1) in %list('4' : '5');
      EmailStatus = STATUS_REFUSED;
      return 'The mail server refused the email: ' + ServerReply + ' (curl +
             exit code ' + exitText + '). 550 or 554 is usually a bad +
             address, a size limit or a relay that does not trust this +
             system; 535 is a failed sign-in.';
    endif;
    return 'The email was not sent: curl ended with exit code ' + exitText +
           ' (' + %trim(errorText) + '). Codes 6, 7 and 28 mean the mail +
           server could not be reached; 26 means an attachment could not be +
           read; 35 and 60 are TLS problems; 67 is a failed sign-in.';
  endif;

  EmailStatus = STATUS_ACCEPTED;
  SentCount = recipients;
  return '';
end-proc;


// Find the tables (CRLPRM, CRLLOG, CRLLGD, CRLLGI): in this program's library first,
// else in the library list.  QTEMP aliases point at them, so the rest of the
// program needs no library name.  No tables: no settings and no log.
dcl-proc FindTables;
  dcl-s library varchar(10);
  dcl-s statement varchar(200);
  dcl-s found int(10);
  dcl-s name char(10);

  library = %trim(Psds.programLibrary);
  exec sql select count(*) into :found from QSYS2.SYSTABLES
            where SYSTEM_TABLE_SCHEMA = :library
              and SYSTEM_TABLE_NAME = 'CRLLOG';
  if sqlcode <> 0 or found = 0;
    exec sql
      select trim(l.SYSTEM_SCHEMA_NAME) into :library
        from QSYS2.LIBRARY_LIST_INFO l
        join QSYS2.SYSTABLES t on t.SYSTEM_TABLE_SCHEMA = l.SYSTEM_SCHEMA_NAME
                              and t.SYSTEM_TABLE_NAME = 'CRLLOG'
       order by l.ORDINAL_POSITION
       fetch first row only;
    if sqlcode <> 0;
      return;
    endif;
  endif;

  for found = 1 to 4;
    name = %subst('CRLPRMCRLLOGCRLLGDCRLLGI' : found * 6 - 5 : 6);
    statement = 'create or replace alias QTEMP.' + %trim(name) + ' for ' +
                library + '.' + %trim(name);
    exec sql execute immediate :statement;
    if sqlcode < 0;
      return;
    endif;
  endfor;
  TableLibrary = library;
  SecretProgram = library + '/CRLPRMB2';
end-proc;


// This system's settings: its CRLPRM row, else the *DEFAULT row, else the
// built-in settings (port 25, no sign-in, no encryption, any domain).
dcl-proc LoadSettings;
  dcl-s system varchar(18);

  clear Setting;
  Setting.emlSec = '*NONE';
  Setting.sgnMtd = '*NONE';
  Setting.vfyCer = 'Y';
  Setting.cpyEml = 'N';
  if TableLibrary = '';
    return;
  endif;

  exec sql values current server into :system;
  exec sql
    select SYSNME, trim(FRMEML), trim(FRMNME), trim(EMLSVR), EMLPOR, EMLSEC,
           VFYCER, trim(CERPTH), SGNMTD, trim(SGNUSR), trim(TKNURL),
           trim(OAUCLT), trim(OAUSCP), trim(ALWDMN), CPYEML, CPYMAX,
           trim(CPYPTH)
      into :Setting
      from QTEMP.CRLPRM
     where SYSNME in (:system, :DEFAULT_ROW) and ACVROW = '1'
     order by case when SYSNME = :DEFAULT_ROW then 2 else 1 end
     fetch first row only;
  if sqlcode <> 0;
    clear Setting;
    Setting.emlSec = '*NONE';
    Setting.sgnMtd = '*NONE';
    Setting.vfyCer = 'Y';
    Setting.cpyEml = 'N';
  endif;
end-proc;


// Write this email's log row before anything is checked, so a blocked email
// is logged too.  A failure here only means there is no log.
dcl-proc LogStart;
  dcl-pi *n;
    toList likeds(AddressList) const;
    ccList likeds(AddressList) const;
    bccList likeds(AddressList) const;
    subject varchar(256) const;
    message varchar(5000) const;
    messageFile varchar(5000) const;
    messageType char(5) const;
    fromAddress varchar(100) const;
    replyTo varchar(256) const;
  end-pi;

  dcl-s itemPath varchar(512);
  dcl-s itemName char(128);
  dcl-s toText varchar(2048);
  dcl-s ccText varchar(2048);
  dcl-s attachText varchar(2600);
  dcl-s attachCount packed(3);
  dcl-s caller char(10);
  dcl-s system char(8);
  dcl-s sender varchar(100);
  dcl-s i int(10);

  if TableLibrary = '';
    return;
  endif;

  // The row has room for as many addresses and paths as fit in 512 (12/11);
  // CRLLGI has all of them (LogItems).
  for i = 1 to toList.count;
    if %trim(toList.address(i)) <> '';
      toText = JoinedUpTo(toText : %trim(toList.address(i)) : 512);
    endif;
  endfor;
  for i = 1 to ccList.count;
    if %trim(ccList.address(i)) <> '';
      ccText = JoinedUpTo(ccText : %trim(ccList.address(i)) : 512);
    endif;
  endfor;
  for i = 1 to Attach.count;
    attachCount += 1;
    attachText = JoinedUpTo(attachText : Attach.path(i) : 512);
  endfor;
  sender = fromAddress;
  if sender = SYSTEM_DEFAULT;
    sender = Setting.frmEml;
  endif;

  // The program that ran the command: the newest program on the call stack
  // below this one that isn't part of the system.
  exec sql
    select PROGRAM_NAME into :caller
      from table(QSYS2.STACK_INFO('*')) s
     where ENTRY_TYPE <> 'LIC'
       and PROGRAM_LIBRARY_NAME not in ('QSYS', 'QSYS2', 'QSQL')
       and PROGRAM_NAME <> :Psds.programName
       and ORDINAL_POSITION <
           (select min(ORDINAL_POSITION) from table(QSYS2.STACK_INFO('*')) m
             where m.PROGRAM_NAME = :Psds.programName)
     order by ORDINAL_POSITION desc
     fetch first row only;
  if sqlcode <> 0;
    caller = '';
  endif;

  system = Setting.sysNme;
  if system = '';
    exec sql values substr(current server, 1, 8) into :system;
  endif;

  exec sql
    select CRLLOGIDN into :LogId
      from final table (
        insert into QTEMP.CRLLOG
               (SYSNME, EMLSTS, SNDPGM, FRMEML, TORLST, CCRLST, SBJTXT, MSGTYP,
                EMLBDY, MSGPTH, ATALST, ATACNT, EMLSVR, EMLPOR, EMLSEC,
                SGNMTD, SGNUSR, ORGLOGIDN, RPYEML)
        values (:system, :STATUS_SENDING, :caller, substr(:sender, 1, 60),
                :toText, :ccText, :subject, :messageType, :message,
                substr(:messageFile, 1, 256), :attachText, :attachCount,
                :Setting.emlSvr, :Setting.emlPor, :Setting.emlSec,
                :Setting.sgnMtd, :Setting.sgnUsr, :ResendOfId,
                substr(:replyTo, 1, 256)));
  if sqlcode <> 0;
    LogId = 0;
    return;
  endif;

  LogItems('T' : toList);
  LogItems('C' : ccList);
  LogItems('B' : bccList);
  for i = 1 to Attach.count;
    itemPath = Attach.path(i);
    itemName = Attach.name(i);
    exec sql
      insert into QTEMP.CRLLGI (CRLLOGIDN, ITMTYP, SEQNBR, ITMVAL, ATANME)
      values (:LogId, 'A', :i, :itemPath, :itemName);
    if sqlcode < 0;
      leave;
    endif;
  endfor;
end-proc;


// Log every address of a list in CRLLGI (T To, C Cc, B Bcc).  The log row
// holds only as many as fit, and no Bcc at all.
dcl-proc LogItems;
  dcl-pi *n;
    itemType char(1) const;
    list likeds(AddressList) const;
  end-pi;

  dcl-s address varchar(256);
  dcl-s sequence int(10);
  dcl-s i int(10);

  for i = 1 to list.count;
    address = %trim(list.address(i));
    if address <> '';
      sequence += 1;
      exec sql
        insert into QTEMP.CRLLGI (CRLLOGIDN, ITMTYP, SEQNBR, ITMVAL)
        values (:LogId, :itemType, :sequence, :address);
      if sqlcode < 0;
        return;
      endif;
    endif;
  endfor;
end-proc;


// The attachments from ATTACH, in the order given.  The command passes each
// entry's offset; an entry's path is VARY, its name blank for *FILE.
dcl-proc ReadAttachments;
  dcl-pi *n;
    parm likeds(AttachParm);
  end-pi;

  dcl-s base pointer;
  dcl-s entryPtr pointer;
  dcl-ds entry likeds(AttachEntry) based(entryPtr);
  dcl-s i int(10);

  clear Attach;
  if parm.count < 1 or parm.count > MAX_ATTACHMENTS;  // *NONE
    return;
  endif;
  base = %addr(parm);
  for i = 1 to parm.count;
    entryPtr = base + parm.offset(i);
    if entry.elements < 1;  // *NONE as a single value
      leave;
    endif;
    if %trim(entry.path) <> '' and %trim(entry.path) <> '*NONE';
      Attach.count += 1;
      Attach.path(Attach.count) = %trim(entry.path);
      Attach.name(Attach.count) = %trim(entry.name);
    endif;
  endfor;
end-proc;


// Finish the log row: the result, the server's reply, the error, and the
// SMTP conversation from curl's trace (sign-in lines hidden).
dcl-proc LogEnd;
  dcl-pi *n;
    problem varchar(512) const;
  end-pi;

  dcl-s lineNumber int(10);
  dcl-s line varchar(1000);
  dcl-s text varchar(1000);
  dcl-s direction char(1);
  dcl-s challenged ind;

  if LogId = 0;
    return;
  endif;

  exec sql
    update QTEMP.CRLLOG
       set EMLSTS = :EmailStatus, CRLCDE = :CurlCode, SVRRPY = :ServerReply,
           ERRMSG = :problem, EMLMID = :MessageId, EMLSZE = :EmailSize,
           CPYPTH = :CopyPath,
           EMLSVR = case when :UsedServer = '' then EMLSVR else :UsedServer end,
           EMLPOR = case when :UsedPort = 0 then EMLPOR else :UsedPort end
     where CRLLOGIDN = :LogId;

  if CopyNote <> '';
    exec sql
      insert into QTEMP.CRLLGD (CRLLOGIDN, SEQNBR, DIRCDE, LNETXT)
      values (:LogId, 0, '*', :CopyNote);
  endif;

  if TracePath = '' or access(TracePath : R_OK) <> 0;
    return;
  endif;

  // One row per line of curl's trace.  A "> AUTH" line, and every line sent
  // after a "< 334" challenge, carries the user, password or token: those
  // are logged as <hidden>.  (A plain cursor: an OLAP insert over IFS_READ
  // is refused by the query governor in a server job, SQL0666.)
  exec sql declare TraceLines cursor for
    select LINE_NUMBER, LINE
      from table(QSYS2.IFS_READ(PATH_NAME => :TracePath)) t
     order by LINE_NUMBER;
  exec sql open TraceLines;
  exec sql fetch TraceLines into :lineNumber, :line;
  dow sqlcode = 0 and lineNumber <= MAX_LOG_LINES;
    direction = '*';
    text = line;
    if %len(line) >= 2 and %subst(line : 2 : 1) = ' '
       and %subst(line : 1 : 1) in %list('>' : '<' : '*');
      direction = %subst(line : 1 : 1);
      text = %subst(line : 3);
    endif;
    if direction = '>' and %len(text) >= 5 and %subst(text : 1 : 5) = 'AUTH ';
      text = 'AUTH ' + %subst(text + ' ' : 6 : %scan(' ' : text + ' ' : 6) - 6) +
             ' <hidden>';
    elseif direction = '>' and challenged;
      text = '<hidden>';
    endif;
    challenged = (direction = '<' and %len(text) >= 3
                  and %subst(text : 1 : 3) = '334');
    exec sql
      insert into QTEMP.CRLLGD (CRLLOGIDN, SEQNBR, DIRCDE, LNETXT)
      values (:LogId, :lineNumber, :direction, :text);
    if sqlcode < 0;
      leave;
    endif;
    exec sql fetch TraceLines into :lineNumber, :line;
  enddo;
  exec sql close TraceLines;
end-proc;


// Keep copies of the body and attachments for resend: under the copy path,
// in a directory named after the log id, one subdirectory per attachment so
// each keeps its own name.  Only when the parameters say so, there is a log
// row, and the email is within the size limit.  Never stops the email.
dcl-proc KeepCopies;
  dcl-s root varchar(256);
  dcl-s directory varchar(300);
  dcl-s path varchar(512);
  dcl-s target varchar(1000);
  dcl-s i int(10);

  if Setting.cpyEml <> 'Y' or LogId = 0;
    return;
  endif;
  if Setting.cpyMax > 0 and EmailSize > Setting.cpyMax * MEGABYTE;
    CopyNote = 'No copy kept: the email is ' + %char(%dech(EmailSize /
               MEGABYTE : 7 : 1)) + ' MB, over the copy limit of ' +
               %char(Setting.cpyMax) + ' MB.';
    return;
  endif;

  // The copy root: anyone may add to it (to keep their copies) but not list
  // or read it; each email's directory is its sender's, closed to others.
  root = Setting.cpyPth;
  if root = '';
    root = '/sndcurleml';
  endif;
  if access(root : X_OK) <> 0;
    if not RunCommand('MKDIR DIR(''' + %scanrpl('''' : '''''' : root) + ''') +
                       DTAAUT(*WX) OBJAUT(*NONE)');
      CopyNote = 'No copy kept: copy path ' + root + ' could not be made (' +
                 CommandError + ').';
      return;
    endif;
  endif;
  directory = root + '/' + %char(LogId);
  if not RunCommand('MKDIR DIR(''' + %scanrpl('''' : '''''' : directory) +
                     ''') DTAAUT(*EXCLUDE) OBJAUT(*NONE)');
    CopyNote = 'No copy kept: ' + directory + ' could not be made (' +
               CommandError + ').';
    return;
  endif;

  if not RunCommand('CPY OBJ(''' + BodyPath + ''') TODIR(''' +
                    %scanrpl('''' : '''''' : directory) + ''')');
    CopyNote = 'Copy incomplete: the message could not be copied (' +
               CommandError + ').';
  endif;
  // each attachment in a numbered folder, under the name shown, so a resend
  // shows the same name
  for i = 1 to Attach.count;
    path = Attach.path(i);
    if Attach.name(i) <> '';
      target = 'TOOBJ(''' + %scanrpl('''' : '''''' : directory + '/' +
               %char(i) + '/' + Attach.name(i)) + ''')';
    else;
      target = 'TODIR(''' + %scanrpl('''' : '''''' : directory) + '/' +
               %char(i) + ''')';
    endif;
    if not RunCommand('MKDIR DIR(''' + %scanrpl('''' : '''''' : directory) +
                       '/' + %char(i) + ''')')
       or not RunCommand('CPY OBJ(''' + %scanrpl('''' : '''''' : path) +
                         ''') ' + target);
      CopyNote = 'Copy incomplete: attachment ' + path + ' could not be +
                 copied (' + CommandError + ').';
    endif;
  endfor;
  CopyPath = directory;
end-proc;


// Read the sign-in password or client secret from validation list CRLVLDL,
// through CRLPRMB2.  Returns '' when found, else what to do.
dcl-proc ReadSecret;
  dcl-pi *n varchar(512);
    secret varchar(512);
  end-pi;

  dcl-s found char(1);
  dcl-s message varchar(256);

  if TableLibrary = '';
    return 'Sign-in is set, but table CRLPRM was not found.';
  endif;
  monitor;
    GetSecret('*GET' : Setting.sysNme : secret : found : message);
  on-error;
    return 'The sign-in password could not be read: ' + SecretProgram +
           ' failed. See the job log.';
  endmon;
  if found <> 'Y';
    return 'Sign-in method ' + %trim(Setting.sgnMtd) + ' is set for ' +
           %trim(Setting.sysNme) + ', but ' + message + ' Set it with command +
           CRLPRM, option 2.';
  endif;
  return '';
end-proc;


// OAuth 2.0 client credentials: post the client id and secret to the token
// URL with curl and take access_token from the JSON reply.
dcl-proc GetToken;
  dcl-pi *n varchar(512);
    secret varchar(512) const;
    token varchar(4096);
  end-pi;

  dcl-s config varchar(4000);
  dcl-s exitText varchar(20);
  dcl-s reply varchar(512);

  if Setting.tknUrl = '' or Setting.oauClt = '';
    return 'Sign-in method *OAUTH2 needs a token URL and an OAuth client. +
           Set them with command CRLPRM.';
  endif;
  config = 'url = "' + ConfigQuote(Setting.tknUrl) + '"' + LF +
           'data-urlencode = "grant_type=client_credentials"' + LF +
           'data-urlencode = "client_id=' + ConfigQuote(Setting.oauClt) +
           '"' + LF +
           'data-urlencode = "client_secret=' + ConfigQuote(secret) + '"' + LF;
  if Setting.oauScp <> '';
    config += 'data-urlencode = "scope=' + ConfigQuote(Setting.oauScp) + '"' +
              LF;
  endif;
  if Setting.vfyCer = 'N';
    config += 'insecure' + LF;
  endif;
  if Setting.cerPth <> '';
    config += 'cacert = "' + ConfigQuote(Setting.cerPth) + '"' + LF;
  endif;
  config += 'silent' + LF + 'show-error' + LF + 'max-time = 60' + LF +
            'output = "' + TokenPath + '"' + LF;
  exec sql call QSYS2.IFS_WRITE_UTF8(PATH_NAME => :ConfigPath, LINE => :config,
                                     OVERWRITE => 'REPLACE',
                                     END_OF_LINE => 'NONE');
  clear config;
  if sqlcode < 0;
    return 'The token request could not be written (' + SqlMessage() + ').';
  endif;
  if not RunCommand('QSH CMD(''export QIBM_MULTI_THREADED=Y; ' + CURL +
                    ' -K ' + ConfigPath + ' 2>' + TracePath + '; echo $? >' +
                    ExitPath + ''')');
    unlink(ConfigPath);
    return 'curl could not be started for the token (' + CommandError + ').';
  endif;
  unlink(ConfigPath);
  exec sql select trim(LINE) into :exitText
             from table(QSYS2.IFS_READ(PATH_NAME => :ExitPath))
            fetch first row only;
  if sqlcode <> 0 or exitText <> '0';
    return 'The OAuth token request to ' + Setting.tknUrl + ' failed (curl +
           exit code ' + exitText + ').';
  endif;
  exec sql
    select coalesce(json_value(d, '$.access_token'), ''),
           coalesce(json_value(d, '$.error_description'),
                    json_value(d, '$.error'), '')
      into :token, :reply
      from (select listagg(LINE, '') within group (order by LINE_NUMBER) d
              from table(QSYS2.IFS_READ(PATH_NAME => :TokenPath)) t) x;
  unlink(TokenPath);
  if sqlcode <> 0 or token = '';
    return 'The OAuth token request was refused: ' + reply;
  endif;
  return '';
end-proc;


// Check that an address is one address, of the form name@domain.name.
dcl-proc CheckAddress;
  dcl-pi *n varchar(512);
    address varchar(256) const;
    what varchar(8) const;
  end-pi;

  dcl-s at int(10);

  at = %scan('@' : address);
  if at <= 1 or at = %len(address)
     or %scan('@' : address : at + 1) > 0
     or %scan('.' : address : at + 1) = 0
     or %scan(' ' : address) > 0 or %scan('"' : address) > 0
     or %scan('\' : address) > 0 or %scan('<' : address) > 0
     or %scan('>' : address) > 0 or %scan(',' : address) > 0
     or %scan(';' : address) > 0;
    return what + ' address "' + address + '" is not one email address. +
           Give one address per entry, like name@example.com.';
  endif;
  return '';
end-proc;


// Is the address's domain one of the allowed domains?  allowedTo is a list
// separated by blanks or commas; a leading @ on an entry is fine.  The
// domain must match exactly (sales.example.com is not example.com).
dcl-proc AllowedAddress;
  dcl-pi *n ind;
    address varchar(256) const;
    allowedTo varchar(512) const;
  end-pi;

  dcl-s domain varchar(256);
  dcl-s list varchar(514);
  dcl-s entry varchar(512);
  dcl-s start int(10) inz(1);
  dcl-s stop int(10);

  domain = %lower(%subst(address : %scan('@' : address) + 1));
  list = %lower(%scanrpl(',' : ' ' : allowedTo)) + ' ';
  dow start <= %len(list);
    stop = %scan(' ' : list : start);
    if stop > start;
      entry = %subst(list : start : stop - start);
      if %subst(entry : 1 : 1) = '@';
        entry = %subst(entry : 2);
      endif;
      if entry = domain;
        return *on;
      endif;
    endif;
    start = stop + 1;
  enddo;
  return *off;
end-proc;


// The size of a stream file in bytes, 0 if it can't be read.
dcl-proc FileSize;
  dcl-pi *n packed(11);
    path varchar(5000) const;
  end-pi;

  dcl-s size packed(11);

  exec sql select DATA_SIZE into :size
             from table(QSYS2.IFS_OBJECT_STATISTICS(
                          START_PATH_NAME => :path,
                          SUBTREE_DIRECTORIES => 'NO')) s
            fetch first row only;
  if sqlcode <> 0;
    size = 0;
  endif;
  return size;
end-proc;


// Add an entry to a comma-separated list.
dcl-proc Joined;
  dcl-pi *n varchar(2600);
    list varchar(2600) const;
    entry varchar(256) const;
  end-pi;

  if list = '';
    return entry;
  endif;
  return list + ', ' + entry;
end-proc;


// Add an entry to a comma-separated list of at most maxLength characters.
// When it doesn't fit, ", ..." ends the list once and the rest are left off.
dcl-proc JoinedUpTo;
  dcl-pi *n varchar(2600);
    list varchar(2600) const;
    entry varchar(512) const;
    maxLength int(10) const;
  end-pi;

  if %len(list) >= 5 and %subst(list : %len(list) - 4) = ', ...';
    return list;
  endif;
  if list = '' and %len(entry) <= maxLength;
    return entry;
  endif;
  if %len(list) + 2 + %len(entry) <= maxLength - 5;
    return list + ', ' + entry;
  endif;
  if list = '';
    return '...';
  endif;
  return list + ', ...';
end-proc;


// Add an address to a To or Cc header value, folded: when the line would
// pass FOLD_AT characters, a new line starts (curl's \r\n, then a blank).
// lineLength counts the current line, starting with the header's name.
dcl-proc FoldedAdd;
  dcl-pi *n;
    header varchar(90000);
    lineLength int(10);
    address varchar(256) const;
    nameLength int(10) const;
  end-pi;

  if header = '';
    header = address;
    lineLength = nameLength + %len(address);
  elseif lineLength + 2 + %len(address) > FOLD_AT;
    header += ',\r\n ' + address;
    lineLength = 1 + %len(address);
  else;
    header += ', ' + address;
    lineLength += 2 + %len(address);
  endif;
end-proc;


// Add a line to the curl config, writing a piece to ConfigPath when it is
// full.  The first piece replaces the file; the rest are appended.
dcl-proc ConfigAdd;
  dcl-pi *n;
    line varchar(16000) const;
  end-pi;

  if %len(ConfigText) + %len(line) + 1 > CONFIG_PIECE;
    ConfigWrite();
  endif;
  ConfigText += line + LF;
end-proc;


// A config line longer than a piece (a To header with hundreds of
// addresses): written in parts, breaking only between parts.
dcl-proc ConfigAddLong;
  dcl-pi *n;
    start varchar(100) const;
    value varchar(90000) const;
    finish varchar(10) const;
  end-pi;

  dcl-s at int(10) inz(1);
  dcl-s part int(10);

  if %len(start) + %len(value) + %len(finish) + 1 <= CONFIG_PIECE;
    ConfigAdd(start + value + finish);
    return;
  endif;
  ConfigWrite();
  ConfigText = start;
  dow at <= %len(value);
    part = %min(%len(value) - at + 1 : CONFIG_PIECE - 200);
    ConfigText += %subst(value : at : part);
    at += part;
    ConfigWrite();
  enddo;
  ConfigText = finish + LF;
end-proc;


// Write what the config holds so far.
dcl-proc ConfigWrite;
  if ConfigText = '' or ConfigFailed;
    return;
  endif;
  if not ConfigStarted;
    exec sql call QSYS2.IFS_WRITE_UTF8(PATH_NAME => :ConfigPath,
                                       LINE => :ConfigText,
                                       OVERWRITE => 'REPLACE',
                                       END_OF_LINE => 'NONE');
  else;
    exec sql call QSYS2.IFS_WRITE_UTF8(PATH_NAME => :ConfigPath,
                                       LINE => :ConfigText,
                                       OVERWRITE => 'APPEND',
                                       END_OF_LINE => 'NONE');
  endif;
  if sqlcode < 0;
    ConfigFailed = *on;
  endif;
  ConfigStarted = *on;
  clear ConfigText;
end-proc;


// The last piece of the config.  It may hold a password, so it is cleared.
dcl-proc ConfigEnd;
  ConfigWrite();
  clear ConfigText;
end-proc;


// The message for a system with no From address or mail server set.
dcl-proc NotSetUp;
  dcl-pi *n varchar(512);
    system varchar(18) const;
    what varchar(20) const;
    parameter varchar(10) const;
  end-pi;

  return 'Nothing was sent: ' + system + ' has no ' + what + ' set up for +
         the *SYSDFT value. Pass it on the command (' + parameter + '), or +
         set it once for this system with command CRLPRM. See the command +
         help.';
end-proc;


// The log id, for the end of the completion or escape message.
dcl-proc LogNote;
  dcl-pi *n varchar(40) end-pi;

  if LogId = 0;
    return '';
  endif;
  return ' Log id ' + %char(LogId) + '.';
end-proc;


// Escape \ and " for a double-quoted curl config value.
dcl-proc ConfigQuote;
  dcl-pi *n varchar(9000);
    text varchar(4500) const;
  end-pi;

  return %scanrpl('"' : '\"' : %scanrpl('\' : '\\' : text));
end-proc;


// Delete this run's private directory and its files.  A file that isn't
// there is fine.
dcl-proc DeleteTempFiles;
  if WorkDir <> '';
    unlink(BodyPath);
    unlink(ConfigPath);
    unlink(TracePath);
    unlink(ExitPath);
    unlink(TokenPath);
    rmdir(WorkDir);
  endif;
end-proc;


// Run a CL command.  Returns *off if it failed, with its message in
// CommandError.  SQL reports every failure as SQL0443, so CommandError is
// the command's own escape message from the job log when there is one.
dcl-proc RunCommand;
  dcl-pi *n ind;
    command varchar(12000) const;
  end-pi;

  dcl-s cmd varchar(12000);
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


// Send a message to the program that ran the command.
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
