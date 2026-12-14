**free
// SNDEMLCP - SNDEML: the email the front end (SNDEMLB1) hands its back end.
//            /COPY member, for SNDEMLB1 and each back end.
//
// A back end is a program in the same library as SNDEMLB1, with two
// parameters:
//   1. Email   likeds(SndEmlEmail_t) const   the email, ready to send
//   2. Result  likeds(SndEmlResult_t)        set by the back end
// It turns the email into its mail product's command(s) and runs them.  The
// shared work is done before it is called:
//   - every address is checked, and *CURRENT is already an address
//   - spooled files are already PDF or text files
//   - every file to attach is at a path of 256 characters at most, whose
//     file name is the name to show in the email
//   - the message is in a stream file (MessagePath), and in Message too
//     when it fits in 5000 characters, with x'25' (LF) for each new line
// A back end never ends in error: it sets Result.Sent off and says why in
// Result.Note, which SNDEMLB1 sends on as its escape message.  It must not
// change or delete the files.  SNDEMLB1 deletes the work directory after
// the back end returns, unless Result.KeepFiles is on (a product that sends
// later, from a queue, still needs them).
//
// Data area SNDEMLPGM, in the same library, names the back end that
// SNDEML uses; command SNDEMLCFG changes it.  A company can write its own
// back end for another mail product with this member and name it there.
//
// 2026-12-10  New.  Ticket 4403.

dcl-c SNDEML_MAX_ADDRESSES 300;     // each of To, Cc and Bcc
dcl-c SNDEML_MAX_FILES 45;          // 25 attachments + 20 spooled files
dcl-c SNDEML_LF x'25';              // a new line in Message

dcl-ds SndEmlEmail_t qualified template;
  toCount int(10);
  to varchar(256) dim(SNDEML_MAX_ADDRESSES);
  ccCount int(10);
  cc varchar(256) dim(SNDEML_MAX_ADDRESSES);
  bccCount int(10);
  bcc varchar(256) dim(SNDEML_MAX_ADDRESSES);
  fromAddr varchar(256);            // *SYSDFT = the product's own default
  replyTo varchar(256);             // '' = none
  subject varchar(256);
  html ind;                         // the message is HTML, not plain text
  messagePath varchar(5000);        // '' = no message
  message varchar(5000);            // the message, when it fits
  messageLength int(10);            // characters in the whole message
  fileCount int(10);
  filePath varchar(256) dim(SNDEML_MAX_FILES);
  fileName varchar(128) dim(SNDEML_MAX_FILES);
  workDir varchar(256);             // private to this send; the back end may write in it
  system char(8);                   // this system's name, for messages
end-ds;

dcl-ds SndEmlResult_t qualified template;
  sent ind;
  keepFiles ind;
  note varchar(2000);               // why it wasn't sent, or what was done differently
end-ds;

// Run a CL command; returns '' when it worked, else the escape message.
dcl-pr SndEmlRun varchar(512);
  command varchar(32702) const;
end-pr;

// A CL string literal: in quotes, with each quote doubled.
dcl-pr SndEmlQuoted varchar(12000);
  text varchar(5000) const;
end-pr;

// Does this object exist (and can this user see it)?
dcl-pr SndEmlExists ind;
  object varchar(21) const;         // LIB/NAME
  type varchar(10) const;           // *CMD, *PGM ...
end-pr;
