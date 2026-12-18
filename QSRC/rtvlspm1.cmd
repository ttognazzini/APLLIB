/* RTVLSTSPLF - Retrieve the last spooled file created by this job.       */
/*              Program RTVLSPB1, help RTVLSPP1.  CL programs only.        */
/*                                                                        */
/* Uses IBM's QSPRILSP API (the file this job or thread created last,     */
/* not the highest number).  Returns the job that OWNS the file: a file   */
/* printed with SPLFOWN(*CURUSRPRF) comes back as the user's QPRTJOB.     */
/* Escape CPF333A when the job has created no spooled file yet.           */
/*                                                                        */
/* Replaces TAATOOL/RTVLSTSPLF (TAA Productivity Tools).  The keywords    */
/* the callers use are the same, so a caller changes only the library.    */
/*                                                                        */
/* CRTPNLGRP PNLGRP(APLLIB/RTVLSPP1) SRCFILE(APLLIB/QSRC) SRCMBR(RTVLSPP1)*/
/* CRTBNDRPG PGM(APLLIB/RTVLSPB1) SRCFILE(APLLIB/QSRC) SRCMBR(RTVLSPB1)   */
/* CRTCMD CMD(APLLIB/RTVLSTSPLF) PGM(APLLIB/RTVLSPB1)                     */
/*        SRCFILE(APLLIB/QSRC) SRCMBR(RTVLSPM1)                           */
/*        HLPPNLGRP(APLLIB/RTVLSPP1) HLPID(RTVLSTSPLF)                    */
/*        ALLOW(*IPGM *BPGM *IMOD *BMOD *IREXX *BREXX)                    */
/* The program and help are named with their library, so the command      */
/* works in jobs without APLLIB in the library list, such as Robot jobs.  */
/*                                                                        */
/* 2026-12-18  First version.  Ticket 4477.                               */

             CMD        PROMPT('Retrieve Last Spooled File')

             PARM       KWD(JOB) TYPE(*CHAR) LEN(10) RTNVAL(*YES) +
                          PROMPT('CL var for JOB          (10)')

             PARM       KWD(USER) TYPE(*CHAR) LEN(10) RTNVAL(*YES) +
                          PROMPT('CL var for USER         (10)')

             PARM       KWD(JOBNBR) TYPE(*CHAR) LEN(6) RTNVAL(*YES) +
                          PROMPT('CL var for JOBNBR        (6)')

             PARM       KWD(SPLFNBR) TYPE(*CHAR) LEN(6) RTNVAL(*YES) +
                          PROMPT('CL var for SPLFNBR       (6)')

             PARM       KWD(FILE) TYPE(*CHAR) LEN(10) RTNVAL(*YES) +
                          PROMPT('CL var for FILE         (10)')
