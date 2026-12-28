/* SNDEML - Send an email: addresses, a message, files and spooled files. */
/*          Program SNDEMLB1, help SNDEMLP1.                              */
/*                                                                        */
/* Programs call this command and never a mail product directly.  It      */
/* checks the addresses, makes the spooled files into PDF or text with    */
/* SPLTOPDF, then hands the email to the back end that sends it on this   */
/* system: curl (SNDCURLEML), RJS, KeyesMail or GumboMail.  The back end  */
/* is named in data area SNDEMLPGM in this command's program library and  */
/* is set with command SNDEMLCFG.  SERVICE picks one for a single call.   */
/*                                                                        */
/* The list sizes keep each list parameter under the 32,767 bytes a CL   */
/* list of lists can hold (CPD000A "List displacement too large").       */
/*                                                                        */
/* CRTPNLGRP PNLGRP(APLLIB/SNDEMLP1) SRCFILE(APLLIB/QSRC) SRCMBR(SNDEMLP1)*/
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/SNDEML) PGM(APLLIB/SNDEMLB1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(SNDEMLM1)                      */
/*          HLPPNLGRP(APLLIB/SNDEMLP1) HLPID(SNDEML)                   */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
/*                                                                        */
/* 2026-12-10  New.  Ticket 4403.                                         */
/* 2026-12-16  PGM, HLPPNLGRP and MSGF named with their library, so it    */
/*             runs as APLLIB/<command> with APLLIB off the library       */
/*             list (Tim, for every APLLIB command).                      */

             CMD        PROMPT('Send Email')

             PARM       KWD(TOADDR) TYPE(*CHAR) LEN(256) DFT(*NONE) +
                          SPCVAL((*NONE ' ') (*CURRENT)) MAX(300) +
                          CASE(*MIXED) PROMPT('To address')

             PARM       KWD(SUBJECT) TYPE(*CHAR) LEN(256) +
                          CASE(*MIXED) VARY(*YES *INT2) +
                          PROMPT('Subject')

             PARM       KWD(CCADDR) TYPE(*CHAR) LEN(256) DFT(*NONE) +
                          SPCVAL((*NONE ' ') (*CURRENT)) MAX(300) +
                          CASE(*MIXED) PROMPT('Cc address')

             PARM       KWD(BCCADDR) TYPE(*CHAR) LEN(256) DFT(*NONE) +
                          SPCVAL((*NONE ' ') (*CURRENT)) MAX(300) +
                          CASE(*MIXED) PROMPT('Bcc address')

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

             PARM       KWD(SPLF) TYPE(SPOOLED) DFT(*NONE) +
                          SNGVAL((*NONE)) MAX(20) +
                          PROMPT('Spooled file')

             PARM       KWD(ATTACH) TYPE(ATTACHMENT) DFT(*NONE) +
                          SNGVAL((*NONE)) MAX(25) +
                          PROMPT('Attachment')

             PARM       KWD(FROMADDR) TYPE(*CHAR) LEN(256) +
                          DFT(*SYSDFT) SPCVAL((*SYSDFT) (*CURRENT)) +
                          CASE(*MIXED) PROMPT('From address')

             PARM       KWD(REPLYTO) TYPE(*CHAR) LEN(256) DFT(*NONE) +
                          SPCVAL((*NONE ' ') (*CURRENT)) +
                          CASE(*MIXED) PROMPT('Reply-to address')

             PARM       KWD(DLTSPLF) TYPE(*CHAR) LEN(4) RSTD(*YES) +
                          DFT(*NO) VALUES(*NO *YES) +
                          PROMPT('Delete spooled files when sent')

             PARM       KWD(SERVICE) TYPE(*CHAR) LEN(10) RSTD(*YES) +
                          DFT(*DFT) VALUES(*DFT *CURL *RJS +
                          *KEYESMAIL *GUMBO) PMTCTL(*PMTRQS) +
                          PROMPT('Send with')

 SPOOLED:    ELEM       TYPE(*NAME) LEN(10) MIN(1) +
                          PROMPT('Spooled file')
             ELEM       TYPE(*CHAR) LEN(28) DFT(*) CASE(*MONO) +
                          CHOICE('*, number/user/name') +
                          PROMPT('Job')
             ELEM       TYPE(*INT4) DFT(*LAST) RANGE(1 999999) +
                          SPCVAL((*LAST -1) (*ONLY 0)) +
                          PROMPT('Spooled file number')
             ELEM       TYPE(*CHAR) LEN(5) RSTD(*YES) DFT(*PDF) +
                          VALUES(*PDF *TXT *BODY) +
                          PROMPT('Send as')
             ELEM       TYPE(*CHAR) LEN(128) DFT(*DFT) +
                          SPCVAL((*DFT ' ')) CASE(*MIXED) +
                          PROMPT('Name shown in the email')

 ATTACHMENT: ELEM       TYPE(*PNAME) LEN(1024) MIN(1) CASE(*MIXED) +
                          VARY(*YES *INT2) PROMPT('IFS path')
             ELEM       TYPE(*CHAR) LEN(128) DFT(*FILE) +
                          SPCVAL((*FILE ' ')) CASE(*MIXED) +
                          PROMPT('Name shown in the email')
