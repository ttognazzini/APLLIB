**free
// SNDEMLGM - SNDEML back end: GumboMail's GSENDMAIL (library GUMBOMAIL).
//
// Written from the GSENDMAIL calls already in APLLIB (EMLSQLB2GM,
// OTOPRCC1GM, SQLCMDD1): TOSMTPNAME((address) ...), CC((address) ...),
// BCC((address) ...), SUBJECT, MSG('text' *TEXTPLAIN|*TEXTHTML),
// OBJ(('path' [type]) ...) and FROM.  A short message on one line goes in
// MSG; a longer one, or one with line breaks, goes as the first OBJ with
// type *TEXTPLAIN or *TEXTHTML, which GumboMail makes the message body.
// GSENDMAIL's list limits aren't known here, so nothing is batched: an
// email whose command is over 32,702 characters is refused.  Reply-To is
// left out (not known for GSENDMAIL) and the completion message says so.
//
// Not tested: GumboMail isn't installed on WINCH400 or WINCHTST.  It
// compiles because the command is a string, and says so clearly at run
// time on a system without GumboMail.
//
// 2026-12-10  New.  Ticket 4403.
ctl-opt main(Main) dftactgrp(*no) actgrp(*caller) option(*srcstmt : *nodebugio);

// Options are here, not on the compile command: it is a plain PDM option 14
exec sql set option commit = *none;

/copy QSRC,SNDEMLCP

dcl-c COMMAND 'GUMBOMAIL/GSENDMAIL';
dcl-c MAX_COMMAND 32702;
dcl-c MAX_MSG 5000;

dcl-proc Main;
  dcl-pi *n;
    email likeds(SndEmlEmail_t) const;
    result likeds(SndEmlResult_t);
  end-pi;

  dcl-s cmd varchar(300000);
  dcl-s problem varchar(512);
  dcl-s textType varchar(10);
  dcl-s i int(10);
  dcl-s objects varchar(32702);

  clear result;
  if not SndEmlExists(COMMAND : '*CMD');
    result.note = 'GumboMail is not installed on ' + %trim(email.system) + ': ' + COMMAND +
                  ' was not found.  Pick another back end with SNDEMLCFG';
    return;
  endif;

  textType = '*TEXTPLAIN';
  if email.html;
    textType = '*TEXTHTML';
  endif;

  cmd = COMMAND;
  if email.toCount > 0;
    cmd += ' TOSMTPNAME(' + Listed(email.to : email.toCount) + ')';
    if email.ccCount > 0;
      cmd += ' CC(' + Listed(email.cc : email.ccCount) + ')';
    endif;
  else;
    cmd += ' TOSMTPNAME(' + Listed(email.cc : email.ccCount) + ')';
    result.note = 'There was no To address, so the Cc addresses were sent as To.';
  endif;
  if email.bccCount > 0;
    cmd += ' BCC(' + Listed(email.bcc : email.bccCount) + ')';
  endif;
  cmd += ' SUBJECT(' + SndEmlQuoted(email.subject) + ')';

  if email.messagePath <> '';
    if email.messageLength <= MAX_MSG and %scan(SNDEML_LF : email.message) = 0;
      cmd += ' MSG(' + SndEmlQuoted(email.message) + ' ' + textType + ')';
    else;
      objects = '(' + SndEmlQuoted(email.messagePath) + ' ' + textType + ')';
    endif;
  endif;
  for i = 1 to email.fileCount;
    objects += ' (' + SndEmlQuoted(email.filePath(i)) + ')';
  endfor;
  if objects <> '';
    cmd += ' OBJ(' + %trim(objects) + ')';
  endif;
  if email.fromAddr <> '*SYSDFT';
    cmd += ' FROM(' + SndEmlQuoted(email.fromAddr) + ')';
  endif;

  if %len(cmd) > MAX_COMMAND;
    result.note = 'the GSENDMAIL command would be ' + %char(%len(cmd)) + ' characters, over +
                  the 32,702 a command can be.  Send to fewer addresses at a time';
    return;
  endif;
  problem = SndEmlRun(cmd);
  if problem <> '';
    result.note = problem;
    return;
  endif;
  if email.replyTo <> '';
    result.note += ' Reply-To was left out (not known for GumboMail).';
  endif;
  result.note = %trim(result.note);
  result.sent = *on;
end-proc;

// GumboMail's list form: ('a') ('b')
dcl-proc Listed;
  dcl-pi *n varchar(300000);
    list varchar(256) dim(SNDEML_MAX_ADDRESSES) const;
    count int(10) const;
  end-pi;

  dcl-s text varchar(300000);
  dcl-s i int(10);

  for i = 1 to count;
    if text <> '';
      text += ' ';
    endif;
    text += '(' + SndEmlQuoted(list(i)) + ')';
  endfor;
  return text;
end-proc;

/copy QSRC,SNDEMLCR
