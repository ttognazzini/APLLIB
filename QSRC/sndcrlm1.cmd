/* SNDCURLEML - Send an email, with attachments, through the SMTP relay   */
/*              using PASE curl.  Program SNDCRLB1, help SNDCRLP1.        */
/*                                                                        */
/* Message text can't hold a line break when the command is run from a    */
/* string (QCMDEXC), so the two characters \n start a new line.  A quoted */
/* value in a command string can't be over 5000 characters, so for a      */
/* longer message write it to a file and name it in MSGSTMF instead.  Any */
/* IFS path works, a source member too (/QSYS.LIB/LIB.LIB/FILE.FILE/      */
/* MBR.MBR); it is converted to UTF-8 and has no length limit of its own. */
/* Attachments are IFS files of any kind (Excel, PDF, text); curl sends   */
/* each one base64 encoded under its own file name.                       */
/*                                                                        */
/* Each system's settings (the domains it may email, the default sender   */
/* and mail server) are system environment variables, not part of this    */
/* source: see SNDCRLB1 and the help text (F1), which lists every limit.  */
/*                                                                        */
/* CRTPNLGRP PNLGRP(APLLIB/SNDCRLP1) SRCFILE(APLLIB/QSRC) SRCMBR(SNDCRLP1)*/
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/SNDCURLEML) PGM(APLLIB/SNDCRLB1)               */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(SNDCRLM1)                      */
/*          HLPPNLGRP(APLLIB/SNDCRLP1) HLPID(SNDCURLEML)               */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
/*                                                                        */
/* 2026-12-07  New.  Written for BACKUPS/RSTBKUB1's help desk ticket.     */
/* 2026-12-08  MSGSTMF, for a message over 5000 characters; help text;    */
/*             FROMADDR and SMTPHOST default to the system's settings.    */
/* 2026-12-09  RESENDOF (shown with F9): the log id of the email being    */
/*             resent, from the history (command CRLLOG).                 */
/* 2026-12-09  For SNDEML (ticket 4403): TOADDR and CCADDR take 300       */
/*             addresses of 256; BCCADDR (envelope only, never a header); */
/*             REPLYTO; MSGSTMF paths to 5000; ATTACH takes 50, each a    */
/*             path and the name shown in the email.  ATTACH('/a/b.pdf')  */
/*             still works; several are ATTACH(('/a') ('/b' 'Name.pdf')). */
/*             The attachment path is 512, not 5000: CL passes ATTACH     */
/*             with 2-byte offsets, so the whole list must fit in 32,767  */
/*             bytes (CPD000A "List displacement too large" otherwise).   */
/* 2026-12-16  PGM, HLPPNLGRP and MSGF named with their library, so it    */
/*             runs as APLLIB/<command> with APLLIB off the library       */
/*             list (Tim, for every APLLIB command).                      */

             CMD        PROMPT('Send email with curl')

             PARM       KWD(TOADDR) TYPE(*CHAR) LEN(256) MIN(1) MAX(300) +
                          CASE(*MIXED) PROMPT('To address')

             PARM       KWD(SUBJECT) TYPE(*CHAR) LEN(256) MIN(1) +
                          CASE(*MIXED) PROMPT('Subject')

             PARM       KWD(CCADDR) TYPE(*CHAR) LEN(256) DFT(*NONE) +
                          SPCVAL((*NONE ' ')) MAX(300) CASE(*MIXED) +
                          PROMPT('Cc address')

             PARM       KWD(BCCADDR) TYPE(*CHAR) LEN(256) DFT(*NONE) +
                          SPCVAL((*NONE ' ')) MAX(300) CASE(*MIXED) +
                          PROMPT('Bcc address')

             PARM       KWD(MSG) TYPE(*CHAR) LEN(5000) DFT(*NONE) +
                          SPCVAL((*NONE ' ')) CASE(*MIXED) +
                          VARY(*YES *INT2) PROMPT('Message (\n = new line)')

             PARM       KWD(MSGSTMF) TYPE(*PNAME) LEN(5000) DFT(*NONE) +
                          SPCVAL((*NONE ' ')) CASE(*MIXED) +
                          VARY(*YES *INT2) +
                          PROMPT('Or message from file (path)')

             PARM       KWD(MSGTYPE) TYPE(*CHAR) LEN(5) RSTD(*YES) +
                          DFT(*TEXT) VALUES(*TEXT *HTML) +
                          PROMPT('Message type')

             PARM       KWD(ATTACH) TYPE(ATTACHMENT) DFT(*NONE) +
                          SNGVAL((*NONE)) MAX(50) +
                          PROMPT('Attachment')

             PARM       KWD(FROMADDR) TYPE(*CHAR) LEN(100) +
                          DFT(*SYSDFT) SPCVAL((*SYSDFT)) +
                          CASE(*MIXED) PROMPT('From address')

             PARM       KWD(REPLYTO) TYPE(*CHAR) LEN(256) DFT(*NONE) +
                          SPCVAL((*NONE ' ')) CASE(*MIXED) +
                          PROMPT('Reply-to address')

             PARM       KWD(SMTPHOST) TYPE(*CHAR) LEN(100) +
                          DFT(*SYSDFT) SPCVAL((*SYSDFT)) CASE(*MIXED) +
                          PROMPT('Mail server')

             PARM       KWD(RESENDOF) TYPE(*DEC) LEN(15 0) DFT(0) +
                          PMTCTL(*PMTRQS) PROMPT('Resend of log id')

 ATTACHMENT: ELEM       TYPE(*PNAME) LEN(512) MIN(1) CASE(*MIXED) +
                          VARY(*YES *INT2) PROMPT('IFS path')
             ELEM       TYPE(*CHAR) LEN(128) DFT(*FILE) +
                          SPCVAL((*FILE ' ')) CASE(*MIXED) +
                          PROMPT('Name shown in the email')
