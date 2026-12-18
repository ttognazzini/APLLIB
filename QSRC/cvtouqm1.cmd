/* CVTOUTQ - Convert an output queue to a database file.                  */
/*           Program CVTOUQB1, help CVTOUQP1, model outfile CVTOUTQP.     */
/*                                                                        */
/* Writes one record per spooled file on the output queue into OUTFILE    */
/* in OUTLIB (record format SPLREC, the format TAATOOL/CVTOUTQ wrote      */
/* before 2014).  An existing OUTFILE is cleared first; a missing one is  */
/* created from CVTOUTQP (CPYF CRTFILE(*YES)).                            */
/*                                                                        */
/* Replaces TAATOOL/CVTOUTQ (TAA Productivity Tools).  The keywords the   */
/* callers use are the same, so a caller changes only the command name.   */
/*                                                                        */
/* CRTPF FILE(APLLIB/CVTOUTQP) SRCFILE(APLLIB/QSRC) SRCMBR(CVTOUTQP)      */
/*       SIZE(*NOMAX)                                                     */
/* CRTPNLGRP PNLGRP(APLLIB/CVTOUQP1) SRCFILE(APLLIB/QSRC) SRCMBR(CVTOUQP1)*/
/* CRTBNDRPG PGM(APLLIB/CVTOUQB1) SRCFILE(APLLIB/QSRC) SRCMBR(CVTOUQB1)   */
/* CRTCMD CMD(APLLIB/CVTOUTQ) PGM(APLLIB/CVTOUQB1)                        */
/*        SRCFILE(APLLIB/QSRC) SRCMBR(CVTOUQM1)                           */
/*        HLPPNLGRP(APLLIB/CVTOUQP1) HLPID(CVTOUTQ)                       */
/* The program and help are named with their library, so the command      */
/* works in jobs without APLLIB in the library list, such as Robot jobs.  */
/* The program finds CVTOUTQP in its own library.                         */
/*                                                                        */
/* 2026-12-17  First version.  Ticket 4477.                               */

             CMD        PROMPT('Convert Output Queue to File')

             PARM       KWD(OUTQ) TYPE(QOUTQ) MIN(1) +
                          PROMPT('Output queue')

             PARM       KWD(OUTLIB) TYPE(*NAME) LEN(10) DFT(QTEMP) +
                          PROMPT('Outfile library')

             PARM       KWD(OUTFILE) TYPE(*NAME) LEN(10) DFT(OUTQP) +
                          PROMPT('Outfile')

 QOUTQ:      QUAL       TYPE(*NAME) LEN(10) MIN(1)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) PROMPT('Library')
