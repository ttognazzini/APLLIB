/* SNDEMLCFG - Configure Send Email: pick the mail product SNDEML sends   */
/*             with on this system.  Program SNDEMLB2, help SNDEMLP1.     */
/*                                                                        */
/* The choice is kept in data area SNDEMLPGM, in the same library as the  */
/* program, as the name of the back-end program.  The prompt shows the    */
/* current choice: SNDEMLB2 is also the prompt override program.  The     */
/* help (F1) is the setup guide for each product.                         */
/*                                                                        */
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/SNDEMLCFG) PGM(APLLIB/SNDEMLB2)                */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(SNDEMLM2)                      */
/*          PMTOVRPGM(APLLIB/SNDEMLB2) HLPPNLGRP(APLLIB/SNDEMLP1)      */
/*          HLPID(SNDEMLCFG) MSGF(QSYS/QCPFMSG) REPLACE(*YES)          */
/*                                                                        */
/* 2026-12-10  New.  Ticket 4403.                                         */
/* 2026-12-16  PGM, PMTOVRPGM, HLPPNLGRP and MSGF named with their        */
/*             library: runs with APLLIB off the library list.            */

             CMD        PROMPT('Configure Send Email')

             PARM       KWD(BACKEND) TYPE(*CHAR) LEN(10) RSTD(*YES) +
                          MIN(1) VALUES(*CURL *RJS *KEYESMAIL *GUMBO) +
                          PROMPT('Send email with')
