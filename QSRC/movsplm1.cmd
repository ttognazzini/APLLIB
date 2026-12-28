/* MOVSPLF - Move spooled files from one output queue to another.        */
/*           Program MOVSPLB1, help MOVSPLP1.                             */
/*                                                                        */
/* Moves every spooled file on the from queue that matches all the        */
/* selections (file, status, form type, user data, user) to the to        */
/* queue.  Only the output queue changes: status, number, pages and every */
/* other attribute stay as they were.  Files that are open, being         */
/* written or printing are left where they are.                           */
/*                                                                        */
/* Replaces TK/MOVESPLF, a copy of the TAA Productivity Tools command     */
/* MOVSPLF.  The keywords are the same, so a caller changes only the      */
/* command name.                                                          */
/*                                                                        */
/* CRTPNLGRP PNLGRP(APLLIB/MOVSPLP1) SRCFILE(APLLIB/QSRC) SRCMBR(MOVSPLP1)*/
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/MOVSPLF) PGM(APLLIB/MOVSPLB1)                  */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(MOVSPLM1)                      */
/*          HLPPNLGRP(APLLIB/MOVSPLP1) HLPID(MOVSPLF)                  */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
/* The program and help are named with their library (as DUPSPLF does),  */
/* so the command works in jobs without APLLIB in the library list, such  */
/* as Robot jobs.                                                         */
/*                                                                        */
/* 2026-12-11  New.  Ticket 4388.                                         */

             CMD        PROMPT('Move Spooled Files')

             PARM       KWD(FROMOUTQ) TYPE(QOUTQ) MIN(1) +
                          PROMPT('From output queue')

             PARM       KWD(TOOUTQ) TYPE(QOUTQ) MIN(1) +
                          PROMPT('To output queue')

             PARM       KWD(FILE) TYPE(*NAME) LEN(10) DFT(*ALL) +
                          SPCVAL((*ALL)) PROMPT('Spooled file')

             PARM       KWD(STATUS) TYPE(*CHAR) LEN(4) RSTD(*YES) +
                          DFT(*ALL) VALUES(*ALL RDY HLD SAV CLO) +
                          PROMPT('Status')

             PARM       KWD(FORMTYPE) TYPE(*CHAR) LEN(10) DFT(*ALL) +
                          SPCVAL((*ALL) (*STD)) PROMPT('Form type')

             PARM       KWD(USRDTA) TYPE(*CHAR) LEN(10) DFT(*ALL) +
                          SPCVAL((*ALL)) CASE(*MIXED) +
                          PROMPT('User data')

             PARM       KWD(USER) TYPE(*NAME) LEN(10) DFT(*ALL) +
                          SPCVAL((*ALL) (*CURRENT)) PROMPT('User')

 QOUTQ:      QUAL       TYPE(*NAME) LEN(10) MIN(1)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) PROMPT('Library')
