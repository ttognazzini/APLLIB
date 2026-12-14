**free
// SNDEMLRJS - SNDEML back end: RJS's SMTPSEND (library RJSSMTP).
//
// What SMTPSEND can't do, and what this program does instead:
//   - No Cc: Cc addresses are sent as To addresses.
//   - No Bcc: each Bcc address gets an email of its own, with only that
//     address in To, so no one sees anyone else's (as OTOPRCC1 does).
//   - 30 To addresses at most: more are sent in batches of 30, one email
//     each.
//   - No Reply-To: it is left out, and the completion message says so.
//   - A message of 5,000 characters at most, and no line breaks in a
//     command string: a text message is sent as HTML, in a fixed-width
//     <pre> block with <br> for each new line, so it looks the same.
//   - 30 attachments at most, sent under their own file names (SNDEMLB1
//     has already made each file's name the name to show).
// RJS's own settings (mail server, default From address) apply.
//
// Not tested: RJS isn't licensed on WINCHTST.  Its first real send is on
// a system where RJS is licensed.
//
// 2026-12-10  New.  Ticket 4403.
ctl-opt main(Main) dftactgrp(*no) actgrp(*caller) option(*srcstmt : *nodebugio);

// Options are here, not on the compile command: it is a plain PDM option 14
exec sql set option commit = *none;

/copy QSRC,SNDEMLCP

dcl-c COMMAND 'RJSSMTP/SMTPSEND';
dcl-c MAX_TO 30;
dcl-c MAX_ATTACH 30;
dcl-c MAX_MESSAGE 5000;

dcl-proc Main;
  dcl-pi *n;
    email likeds(SndEmlEmail_t) const;
    result likeds(SndEmlResult_t);
  end-pi;

  dcl-s rest varchar(32702);
  dcl-s body varchar(20000);
  dcl-s problem varchar(512);
  dcl-s recipients varchar(256) dim(600);
  dcl-s count int(10);
  dcl-s i int(10);
  dcl-s j int(10);
  dcl-s batch varchar(9000);
  dcl-s emails int(10);

  clear result;
  if not SndEmlExists(COMMAND : '*CMD');
    result.note = 'RJS SMTP is not installed on ' + %trim(email.system) + ': ' + COMMAND +
                  ' was not found.  Pick another back end with SNDEMLCFG';
    return;
  endif;
  if email.fileCount > MAX_ATTACH;
    result.note = 'RJS SMTPSEND takes ' + %char(MAX_ATTACH) + ' attachments at most; this email +
                  has ' + %char(email.fileCount);
    return;
  endif;

  // Everything but the addresses
  rest = ' SUBJECT(' + SndEmlQuoted(email.subject) + ')';
  if email.messagePath <> '';
    if email.messageLength > MAX_MESSAGE;
      result.note = 'RJS SMTPSEND takes a message of ' + %char(MAX_MESSAGE) + ' characters at +
                    most; this one is ' + %char(email.messageLength) + '.  Send the long text +
                    as an attachment, or send with curl (SNDEMLCFG)';
      return;
    endif;
    if email.html;
      body = %scanrpl(SNDEML_LF : ' ' : email.message);
    else;
      body = '<pre style="font-family: Consolas, ''Courier New'', monospace">' +
             %scanrpl(SNDEML_LF : '<br>' :
               %scanrpl('>' : '&gt;' : %scanrpl('<' : '&lt;' : %scanrpl('&' : '&amp;' :
               email.message)))) + '</pre>';
    endif;
    if %len(body) > MAX_MESSAGE;
      result.note = 'the message is ' + %char(%len(body)) + ' characters once made into HTML +
                    for RJS, which takes ' + %char(MAX_MESSAGE) + ' at most.  Shorten it, or +
                    send with curl (SNDEMLCFG)';
      return;
    endif;
    rest += ' MESSAGE(' + SndEmlQuoted(body) + ') CONTYPE(''text/html'')';
  endif;
  if email.fileCount > 0;
    rest += ' ATTACHMENT(';
    for i = 1 to email.fileCount;
      rest += ' ' + SndEmlQuoted(email.filePath(i));
    endfor;
    rest += ')';
  endif;
  if email.fromAddr <> '*SYSDFT';
    rest += ' FROMADDR(' + SndEmlQuoted(email.fromAddr) + ')';
  endif;

  // To and Cc together, 30 to an email
  for i = 1 to email.toCount;
    count += 1;
    recipients(count) = email.to(i);
  endfor;
  for i = 1 to email.ccCount;
    count += 1;
    recipients(count) = email.cc(i);
  endfor;
  i = 1;
  dow i <= count;
    batch = '';
    for j = i to %min(i + MAX_TO - 1 : count);
      batch += ' ' + SndEmlQuoted(recipients(j));
    endfor;
    problem = SndEmlRun(COMMAND + ' TOADDR(' + batch + ')' + rest);
    if problem <> '';
      result.note = Sofar(emails) + problem;
      return;
    endif;
    emails += 1;
    i += MAX_TO;
  enddo;

  // Each Bcc address on its own
  for i = 1 to email.bccCount;
    problem = SndEmlRun(COMMAND + ' TOADDR(' + SndEmlQuoted(email.bcc(i)) + ')' + rest);
    if problem <> '';
      result.note = Sofar(emails) + 'failed for Bcc ' + email.bcc(i) + ': ' + problem;
      return;
    endif;
    emails += 1;
  endfor;

  if email.ccCount > 0;
    result.note += ' RJS has no Cc, so the Cc addresses were sent as To.';
  endif;
  if email.replyTo <> '';
    result.note += ' RJS has no Reply-To, so it was left out.';
  endif;
  if emails > 1;
    result.note += ' It went as ' + %char(emails) + ' emails (RJS takes 30 To addresses, and +
                   each Bcc address gets its own).';
  endif;
  result.note = %trim(result.note);
  result.sent = *on;
end-proc;

dcl-proc Sofar;
  dcl-pi *n varchar(100);
    emails int(10) const;
  end-pi;

  if emails = 0;
    return '';
  endif;
  return %char(emails) + ' of the emails went, then: ';
end-proc;

/copy QSRC,SNDEMLCR
