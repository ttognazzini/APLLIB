/* SPLTOPDF - Copy a spooled file to a PDF with page margins.            */
/*            Program SPLPDFB1, help SPLPDFP1.                            */
/*                                                                        */
/* IBM's CPYSPLF WSCST(*PDF) makes the page exactly as big as the report, */
/* so the first and last characters touch the edge of the paper.  This    */
/* command writes a PDF on real paper (letter by default) with a margin   */
/* all round (1/4 inch by default), in the largest print that fits the    */
/* report's longest line and longest page: any width up to 378 columns    */
/* fits on one page.  It prints from any PDF viewer at actual size,       */
/* exactly as it looks.  The original spooled file is not changed.  Every */
/* parameter but FILE has a default.                                      */
/*                                                                        */
/* CRTPNLGRP PNLGRP(APLLIB/SPLPDFP1) SRCFILE(APLLIB/QSRC) SRCMBR(SPLPDFP1)*/
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/SPLTOPDF) PGM(APLLIB/SPLPDFB1)                 */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(SPLPDFM1)                      */
/*          HLPPNLGRP(APLLIB/SPLPDFP1) HLPID(SPLTOPDF)                 */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
/*                                                                        */
/* 2026-12-09  New.  Ticket 4403.                                         */
/* 2026-12-09  Any width to 378 columns; *LEDGER and *A3; MARGIN 0.25.   */
/* 2026-12-16  PGM, HLPPNLGRP and MSGF named with their library, so it    */
/*             runs as APLLIB/<command> with APLLIB off the library       */
/*             list (Tim, for every APLLIB command).                      */

             CMD        PROMPT('Spooled File to PDF')

             PARM       KWD(FILE) TYPE(*NAME) LEN(10) MIN(1) +
                          PROMPT('Spooled file')

             PARM       KWD(JOB) TYPE(QJOB) DFT(*) SNGVAL((*)) +
                          PROMPT('Job name')

             PARM       KWD(SPLNBR) TYPE(*INT4) DFT(*LAST) +
                          RANGE(1 999999) SPCVAL((*LAST -1) +
                          (*ONLY 0)) PROMPT('Spooled file number')

             PARM       KWD(TOSTMF) TYPE(*PNAME) LEN(5000) +
                          DFT(*DFT) SPCVAL((*DFT)) CASE(*MIXED) +
                          VARY(*YES *INT2) PROMPT('To stream file')

             PARM       KWD(STMFOPT) TYPE(*CHAR) LEN(8) RSTD(*YES) +
                          DFT(*REPLACE) VALUES(*REPLACE *NONE) +
                          PROMPT('Stream file option')

             PARM       KWD(MARGIN) TYPE(*DEC) LEN(3 2) DFT(0.25) +
                          RANGE(0 2) PROMPT('Margin, inches')

             PARM       KWD(PAPER) TYPE(*CHAR) LEN(7) RSTD(*YES) +
                          DFT(*LETTER) VALUES(*LETTER *LEGAL +
                          *LEDGER *A4 *A3) PROMPT('Paper size')

             PARM       KWD(ORIENT) TYPE(*CHAR) LEN(10) RSTD(*YES) +
                          DFT(*AUTO) VALUES(*AUTO *PORTRAIT +
                          *LANDSCAPE) PROMPT('Orientation')

 QJOB:       QUAL       TYPE(*NAME) LEN(10) MIN(1)
             QUAL       TYPE(*NAME) LEN(10) MIN(1) PROMPT('User')
             QUAL       TYPE(*CHAR) LEN(6) MIN(1) RANGE('000000' +
                          '999999') FULL(*YES) PROMPT('Number')
