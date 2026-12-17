**free
// SNDEMLKM - SNDEML back end: KeyesMail (library KMLIB).
//
// KeyesMail builds an email in a member of its mail file in steps:
// KMLTXTM starts it (addresses, subject, text), then KMLPCFAT adds each
// attachment, and the last attachment (ANUMBER(*LAST)) sends it.  With no
// attachment, KMLTXTM sends it itself (SENDMBR(*YES)).
//
// What KeyesMail can't do, and what this program does instead:
//   - No Cc: Cc addresses are sent as To addresses.
//   - No Bcc: each Bcc address gets an email of its own.
//   - 10 To addresses of 60 characters at most: more go in batches of 10;
//     a longer address is refused.
//   - A subject of 60 characters: a longer one is cut, and the completion
//     message says so.
//   - Text of 1,024 characters on one line, and no HTML: a longer message,
//     one with line breaks, or HTML is attached as Message.txt (or .html)
//     and the text says so.
//   - Attachments are a folder of 50 and a file name of 42 characters at
//     most: a longer name is refused.
// KeyesMail sends from its own queue, so the files are kept (KeepFiles),
// an attachment from outside the work directory is copied into it first,
// and SNDEMLB1 deletes them after 7 days.
//
// Not tested: KeyesMail isn't licensed on WINCHTST.  The mail member name
// is K + the job number + 3 digits from the time; two emails from one job
// in the same second, 1000 seconds apart, would share a name.
//
// 2026-12-10  New.  Ticket 4403.
ctl-opt main(Main) dftactgrp(*no) actgrp(*caller) option(*srcstmt : *nodebugio);

// Options are here, not on the compile command: it is a plain PDM option 14
exec sql set option commit = *none;

/copy QSRC,SNDEMLCP

dcl-c MAX_TO 10;
dcl-c MAX_ADDRESS 60;
dcl-c MAX_SUBJECT 60;
dcl-c MAX_TEXT 1024;
dcl-c MAX_FOLDER 50;
dcl-c MAX_FILE_NAME 42;

dcl-ds Status psds qualified;
  jobNumber char(6) pos(264);
end-ds;

dcl-s Rest varchar(3000);            // KMLTXTM's parameters but the addresses
dcl-s Folder varchar(256) dim(46);
dcl-s FileName varchar(128) dim(46);
dcl-s Files int(10);
dcl-s Emails int(10);

dcl-proc Main;
  dcl-pi *n;
    email likeds(SndEmlEmail_t) const;
    result likeds(SndEmlResult_t);
  end-pi;

  dcl-s problem varchar(512);
  dcl-s recipients varchar(256) dim(600);
  dcl-s count int(10);
  dcl-s i int(10);
  dcl-s j int(10);
  dcl-s batch varchar(1000);
  dcl-s name varchar(20);
  dcl-s copy varchar(256);
  dcl-s path varchar(256);
  dcl-s subject varchar(256);
  dcl-s slash int(10);

  clear result;
  result.keepFiles = *on;
  if not SndEmlExists('KMLIB/KMLTXTM' : '*CMD');
    result.note = 'KeyesMail is not installed on ' + %trim(email.system) + ': KMLIB/KMLTXTM was +
                  not found.  Pick another back end with SNDEMLCFG';
    return;
  endif;

  // Addresses: To and Cc together; each one 60 characters at most
  for i = 1 to email.toCount;
    count += 1;
    recipients(count) = email.to(i);
  endfor;
  for i = 1 to email.ccCount;
    count += 1;
    recipients(count) = email.cc(i);
  endfor;
  for i = 1 to count;
    if %len(recipients(i)) > MAX_ADDRESS;
      result.note = 'KeyesMail takes addresses of 60 characters at most: ' + recipients(i);
      return;
    endif;
  endfor;
  for i = 1 to email.bccCount;
    if %len(email.bcc(i)) > MAX_ADDRESS;
      result.note = 'KeyesMail takes addresses of 60 characters at most: ' + email.bcc(i);
      return;
    endif;
  endfor;
  if %len(email.fromAddr) > MAX_ADDRESS or %len(email.replyTo) > MAX_ADDRESS;
    result.note = 'KeyesMail takes a From or Reply-to address of 60 characters at most';
    return;
  endif;

  // The files: a folder and a name.  KeyesMail reads them later, from its
  // queue, so a file outside the work directory is copied into it first:
  // the caller may delete its own file as soon as SNDEML returns.
  for i = 1 to email.fileCount;
    path = email.filePath(i);
    if %len(path) <= %len(email.workDir) + 1 or
       %subst(path : 1 : %len(email.workDir) + 1) <> email.workDir + '/';
      copy = email.workDir + '/k' + %char(i);
      problem = SndEmlRun('MKDIR DIR(' + SndEmlQuoted(copy) + ')');
      if problem = '';
        problem = SndEmlRun('CPY OBJ(' + SndEmlQuoted(path) + ') TOOBJ(' +
                            SndEmlQuoted(copy + '/' + email.fileName(i)) + ')');
      endif;
      if problem <> '';
        result.note = 'attachment ' + path + ' could not be copied for KeyesMail (' + problem + ')';
        return;
      endif;
      path = copy + '/' + email.fileName(i);
    endif;
    slash = %scanr('/' : path);
    Files += 1;
    Folder(Files) = %subst(path : 1 : slash - 1);
    FileName(Files) = email.fileName(i);
  endfor;

  subject = email.subject;
  if %len(subject) > MAX_SUBJECT;
    subject = %subst(subject : 1 : MAX_SUBJECT);
    result.note = 'KeyesMail takes a subject of 60 characters, so it was cut.';
  endif;
  Rest = ' SUBJECT(' + SndEmlQuoted(subject) + ')';
  if email.fromAddr <> '*SYSDFT';
    Rest += ' FROMADDR(' + SndEmlQuoted(email.fromAddr) + ')';
  endif;
  if email.replyTo <> '';
    Rest += ' REPLYTO(' + SndEmlQuoted(email.replyTo) + ')';
  endif;

  // The message: as TEXT when it is short plain text on one line,
  // otherwise attached
  if email.messagePath <> '';
    if not email.html and email.messageLength <= MAX_TEXT and
       %scan(SNDEML_LF : email.message) = 0;
      Rest += ' TEXT(' + SndEmlQuoted(email.message) + ')';
    else;
      name = 'Message.txt';
      if email.html;
        name = 'Message.html';
      endif;
      copy = email.workDir + '/km';
      problem = SndEmlRun('MKDIR DIR(' + SndEmlQuoted(copy) + ')');
      if problem = '';
        problem = SndEmlRun('CPY OBJ(' + SndEmlQuoted(email.messagePath) + ') TOOBJ(' +
                            SndEmlQuoted(copy + '/' + name) + ')');
      endif;
      if problem <> '';
        result.note = 'the message could not be copied to attach it (' + problem + ')';
        return;
      endif;
      Files += 1;
      Folder(Files) = copy;
      FileName(Files) = name;
      Rest += ' TEXT(' + SndEmlQuoted('The message is in the attached file ' + name + '.') + ')';
      result.note += ' The message is attached as ' + name + ' (KeyesMail sends text of 1,024 +
                     characters on one line, and no HTML).';
    endif;
  endif;

  for i = 1 to Files;
    if %len(Folder(i)) > MAX_FOLDER or %len(FileName(i)) > MAX_FILE_NAME;
      result.note = 'KeyesMail takes a folder of 50 and a file name of 42 characters at most: ' +
                    Folder(i) + '/' + FileName(i);
      return;
    endif;
  endfor;

  // To and Cc, 10 to an email, then each Bcc address on its own
  i = 1;
  dow i <= count;
    batch = '';
    for j = i to %min(i + MAX_TO - 1 : count);
      batch += ' ' + SndEmlQuoted(recipients(j));
    endfor;
    problem = SendOne(batch);
    if problem <> '';
      result.note = problem;
      return;
    endif;
    i += MAX_TO;
  enddo;
  for i = 1 to email.bccCount;
    problem = SendOne(SndEmlQuoted(email.bcc(i)));
    if problem <> '';
      result.note = 'failed for Bcc ' + email.bcc(i) + ': ' + problem;
      return;
    endif;
  endfor;

  if email.ccCount > 0;
    result.note += ' KeyesMail has no Cc, so the Cc addresses were sent as To.';
  endif;
  if Emails > 1;
    result.note += ' It went as ' + %char(Emails) + ' emails (KeyesMail takes 10 To addresses, +
                   and each Bcc address gets its own).';
  endif;
  result.note = %trim(result.note);
  result.sent = *on;
end-proc;

// One email: KMLTXTM, then KMLPCFAT for each file
dcl-proc SendOne;
  dcl-pi *n varchar(512);
    addresses varchar(1000) const;
  end-pi;

  dcl-s member char(10);
  dcl-s problem varchar(512);
  dcl-s number varchar(7);
  dcl-s i int(10);
  dcl-s now char(20);
  dcl-s seq packed(3 : 0);
  dcl-s sendNow varchar(4);

  Emails += 1;
  now = %char(%timestamp() : *iso0);
  seq = %rem(%dec(%subst(now : 11 : 4) : 4 : 0) + Emails : 1000);
  member = 'K' + Status.jobNumber + %editc(seq : 'X');
  // With attachments, the last KMLPCFAT sends it
  sendNow = '*YES';
  if Files > 0;
    sendNow = '*NO';
  endif;
  problem = SndEmlRun('KMLIB/KMLTXTM MAILMBR(' + member + ') TOADDR(' + addresses + ')' + Rest +
                      ' SENDMBR(' + sendNow + ')');
  if problem <> '';
    return problem;
  endif;
  for i = 1 to Files;
    select;
      when Files = 1;
        number = '*ONLY';
      when i = Files;
        number = '*LAST';
      other;
        number = '*MIDDLE';
    endsl;
    problem = SndEmlRun('KMLIB/KMLPCFAT MAILMBR(' + member + ') FOLDER(' +
                        SndEmlQuoted(Folder(i)) + ') FILENAME(' + SndEmlQuoted(FileName(i)) +
                        ') ANUMBER(' + number + ')');
    if problem <> '';
      return 'attachment ' + FileName(i) + ': ' + problem;
    endif;
  endfor;
  return '';
end-proc;

/copy QSRC,SNDEMLCR
