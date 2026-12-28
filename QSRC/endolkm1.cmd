/* ENDOBJLCK - End the jobs that hold a lock on an object.                */
/*             Program ENDOLKB1, help ENDOLKP1.                           */
/*                                                                        */
/* Finds every job that holds or waits for a lock on the object (for a    */
/* file, its members too) and ends it with ENDJOB OPTION(*IMMED).  It     */
/* never ends the job that runs the command, or system and subsystem      */
/* monitor jobs.  JOBTYPE picks which other jobs end (interactive only    */
/* by default), EXCLGRP spares members of the groups named, and           */
/* PREVIEW(*YES) only lists the jobs.  One message per job goes to the    */
/* job log.                                                               */
/*                                                                        */
/* The program does not adopt authority.  Ending another user's job       */
/* needs *JOBCTL, from the user or from the program that calls the        */
/* command (adopted authority).                                           */
/*                                                                        */
/* CRTPNLGRP PNLGRP(APLLIB/ENDOLKP1) SRCFILE(APLLIB/QSRC) SRCMBR(ENDOLKP1)*/
/* CRTSQLRPGI OBJ(APLLIB/ENDOLKB1) SRCFILE(APLLIB/QSRC) SRCMBR(ENDOLKB1)  */
/* To build (BLDAPLC1 runs the same command):                             */
/*    CRTCMD CMD(APLLIB/ENDOBJLCK) PGM(APLLIB/ENDOLKB1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(ENDOLKM1)                         */
/*          HLPPNLGRP(APLLIB/ENDOLKP1) HLPID(ENDOBJLCK)                   */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                              */
/* The program and help are named with their library, so the command      */
/* works in jobs without APLLIB in the library list, such as Robot jobs.  */

             CMD        PROMPT('End Jobs Holding Object Lock')

             PARM       KWD(OBJ) TYPE(QOBJ) MIN(1) PROMPT('Object')

             PARM       KWD(OBJTYPE) TYPE(*CHAR) LEN(7) DFT(*FILE) +
                          PROMPT('Object type')

             PARM       KWD(JOBTYPE) TYPE(*CHAR) LEN(10) RSTD(*YES) +
                          DFT(*INTER) VALUES(*INTER *BATCH *PRESTART +
                          *AUTOSTART *WRITER) SNGVAL((*ALL)) MAX(5) +
                          PROMPT('Job types to end')

             PARM       KWD(EXCLGRP) TYPE(*NAME) LEN(10) DFT(*NONE) +
                          SNGVAL((*NONE)) MAX(10) +
                          PROMPT('Skip members of group')

             PARM       KWD(LOGLMT) TYPE(*INT4) DFT(*SAME) +
                          RANGE(0 999999) SPCVAL((*SAME -1) (*NOMAX +
                          -2)) PROMPT('Job log maximum entries')

             PARM       KWD(PREVIEW) TYPE(*CHAR) LEN(4) RSTD(*YES) +
                          DFT(*NO) VALUES(*NO *YES) +
                          PROMPT('Only list the jobs')

 QOBJ:       QUAL       TYPE(*NAME) LEN(10) MIN(1)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) PROMPT('Library')
