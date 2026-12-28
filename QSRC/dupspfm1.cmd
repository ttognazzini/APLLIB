/* DUPSPLF - Duplicate a spooled file.                                    */
/*           Program DUPSPFB1, help DUPSPFP1.                             */
/*                                                                        */
/* Makes a copy of a spooled file, with every attribute of the original   */
/* (status, hold, pages, overlay ...) except the ones given here: a new   */
/* name, output queue, form type, number of copies or user data.  The     */
/* copy belongs to the job that runs the command.                         */
/*                                                                        */
/* CRTPNLGRP PNLGRP(APLLIB/DUPSPFP1) SRCFILE(APLLIB/QSRC) SRCMBR(DUPSPFP1)*/
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/DUPSPLF) PGM(APLLIB/DUPSPFB1)                  */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(DUPSPFM1)                      */
/*          HLPPNLGRP(APLLIB/DUPSPFP1) HLPID(DUPSPLF)                  */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
/* The program and help are named with their library, so the command      */
/* works in jobs without APLLIB in the library list, such as Robot jobs.  */

             CMD        PROMPT('Duplicate Spooled File')

             PARM       KWD(FILE) TYPE(*NAME) LEN(10) MIN(1) +
                          PROMPT('Spooled file')

             PARM       KWD(NEWSPLF) TYPE(*NAME) LEN(10) DFT(*SAME) +
                          SPCVAL((*SAME)) PROMPT('New spooled file name')

             PARM       KWD(JOB) TYPE(QJOB) DFT(*) SNGVAL((*)) +
                          PROMPT('Job name')

             PARM       KWD(SPLNBR) TYPE(*INT4) DFT(*ONLY) +
                          RANGE(1 999999) SPCVAL((*ONLY 0) (*LAST -1)) +
                          PROMPT('Spooled file number')

             PARM       KWD(OUTQ) TYPE(QOUTQ) DFT(*SAME) +
                          SNGVAL((*SAME)) PROMPT('Output queue')

             PARM       KWD(FORMTYPE) TYPE(*CHAR) LEN(10) DFT(*SAME) +
                          SPCVAL((*SAME) (*STD)) PROMPT('Form type')

             PARM       KWD(COPIES) TYPE(*INT4) DFT(*SAME) +
                          RANGE(1 255) SPCVAL((*SAME -1)) +
                          PROMPT('Copies')

             PARM       KWD(USRDTA) TYPE(*CHAR) LEN(10) DFT(*SAME) +
                          SPCVAL((*SAME)) CASE(*MIXED) +
                          PROMPT('User data')

 QJOB:       QUAL       TYPE(*NAME) LEN(10) MIN(1)
             QUAL       TYPE(*NAME) LEN(10) MIN(1) PROMPT('User')
             QUAL       TYPE(*CHAR) LEN(6) RANGE('000000' '999999') +
                          FULL(*YES) MIN(1) PROMPT('Number')

 QOUTQ:      QUAL       TYPE(*NAME) LEN(10) MIN(1)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) PROMPT('Library')
