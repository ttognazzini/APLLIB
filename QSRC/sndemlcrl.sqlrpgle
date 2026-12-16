**free
// SNDEMLCRL - SNDEML back end: curl, through command SNDCURLEML.
//
// SNDCURLEML does everything SNDEML can: To, Cc and a real Bcc (the Bcc
// addresses go only to the mail server, so one email is enough and no one
// sees them), HTML, Reply-To, attachments under their own names, and a
// message of any length (MSGSTMF).  Its settings (mail server, sign-in,
// allowed domains) are kept with command CRLPRM, and every send is in its
// history, command CRLLOG.
//
// SNDCURLEML is used from this program's library, never the library
// list.  It needs at least one To address, so when there are only Cc
// addresses they are sent as To.
//
// A command string can be 32,702 characters at most.  When every address
// doesn't fit in one, the To and Cc addresses and as many Bcc addresses as
// fit go in the first email, and each Bcc address left over gets an email
// of its own.
//
// 2026-12-10  New.  Ticket 4403.
// 2026-12-16  SNDCURLEML only from this program's library (it was the library list
//             when it wasn't there), so it runs with APLLIB off the library list.
ctl-opt main(Main) dftactgrp(*no) actgrp(*caller) option(*srcstmt : *nodebugio);

// Options are here, not on the compile command: it is a plain PDM option 14
exec sql set option commit = *none;

/copy QSRC,SNDEMLCP

dcl-c MAX_COMMAND 32702;

dcl-ds Status psds qualified;
  library char(10) pos(81);
end-ds;

dcl-proc Main;
  dcl-pi *n;
    email likeds(SndEmlEmail_t) const;
    result likeds(SndEmlResult_t);
  end-pi;

  dcl-s command varchar(21);
  dcl-s rest varchar(32702);
  dcl-s toPart varchar(100000);
  dcl-s ccPart varchar(100000);
  dcl-s bccPart varchar(32702);
  dcl-s problem varchar(512);
  dcl-s i int(10);
  dcl-s fitted int(10);
  dcl-s alone int(10);

  clear result;
  command = %trim(Status.library) + '/SNDCURLEML';
  if not SndEmlExists(command : '*CMD');
    result.note = 'command SNDCURLEML (curl) was not found on ' + %trim(email.system) +
                  ' in library ' + %trim(Status.library);
    return;
  endif;
  if %len(email.fromAddr) > 100;
    result.note = 'SNDCURLEML takes a From address of 100 characters at most';
    return;
  endif;

  // Everything but the addresses
  rest = ' SUBJECT(' + SndEmlQuoted(email.subject) + ')';
  if email.messagePath <> '';
    rest += ' MSGSTMF(' + SndEmlQuoted(email.messagePath) + ')';
  endif;
  if email.html;
    rest += ' MSGTYPE(*HTML)';
  endif;
  if email.fileCount > 0;
    rest += ' ATTACH(';
    for i = 1 to email.fileCount;
      rest += '(' + SndEmlQuoted(email.filePath(i)) + ' ' +
              SndEmlQuoted(email.fileName(i)) + ')';
    endfor;
    rest += ')';
  endif;
  if email.fromAddr <> '*SYSDFT';
    rest += ' FROMADDR(' + SndEmlQuoted(email.fromAddr) + ')';
  endif;
  if email.replyTo <> '';
    rest += ' REPLYTO(' + SndEmlQuoted(email.replyTo) + ')';
  endif;

  if email.toCount > 0;
    toPart = ' TOADDR(' + Listed(email.to : 1 : email.toCount) + ')';
    if email.ccCount > 0;
      ccPart = ' CCADDR(' + Listed(email.cc : 1 : email.ccCount) + ')';
    endif;
  else;
    toPart = ' TOADDR(' + Listed(email.cc : 1 : email.ccCount) + ')';
    result.note = 'SNDCURLEML needs a To address, so the Cc addresses were sent as To.';
  endif;
  if %len(command) + %len(toPart) + %len(ccPart) + %len(rest) + 300 > MAX_COMMAND;
    result.note = 'the To and Cc addresses don''t fit in one command (32,702 characters).  Send +
                  to a smaller list, or put most of them in Bcc';
    return;
  endif;

  // As many Bcc addresses as fit; any left get an email each
  fitted = 0;
  for i = 1 to email.bccCount;
    if %len(command) + %len(toPart) + %len(ccPart) + %len(rest) + %len(bccPart) +
       %len(email.bcc(i)) + 20 > MAX_COMMAND;
      leave;
    endif;
    if bccPart = '';
      bccPart = ' BCCADDR(';
    else;
      bccPart += ' ';
    endif;
    bccPart += SndEmlQuoted(email.bcc(i));
    fitted = i;
  endfor;
  if bccPart <> '';
    bccPart += ')';
  endif;

  problem = SndEmlRun(command + toPart + ccPart + bccPart + rest);
  if problem <> '';
    result.note = problem;
    return;
  endif;
  for i = fitted + 1 to email.bccCount;
    problem = SndEmlRun(command + ' TOADDR(' + SndEmlQuoted(email.bcc(i)) + ')' + rest);
    if problem <> '';
      result.note = 'the email went to the To and Cc addresses and ' + %char(i - 1) + ' Bcc +
                    addresses, then failed for ' + email.bcc(i) + ': ' + problem;
      return;
    endif;
    alone += 1;
  endfor;
  if alone > 0;
    result.note += ' The Bcc list didn''t fit in one command, so ' + %char(alone) +
                   ' Bcc addresses were each sent an email of their own.';
  endif;
  result.sent = *on;
end-proc;

dcl-proc Listed;
  dcl-pi *n varchar(100000);
    list varchar(256) dim(SNDEML_MAX_ADDRESSES) const;
    first int(10) const;
    last int(10) const;
  end-pi;

  dcl-s text varchar(100000);
  dcl-s i int(10);

  for i = first to last;
    if text <> '';
      text += ' ';
    endif;
    text += SndEmlQuoted(list(i));
  endfor;
  return text;
end-proc;

/copy QSRC,SNDEMLCR
