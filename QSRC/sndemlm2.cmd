/* SNDEMLCFG - Configure Send Email: pick the mail product SNDEML sends   */
/*             with on this system.  Program SNDEMLB2, help SNDEMLP1.     */
/*                                                                        */
/* The choice is kept in data area SNDEMLPGM, in the same library as the  */
/* program, as the name of the back-end program.  The prompt shows the    */
/* current choice: SNDEMLB2 is also the prompt override program.  The     */
/* help (F1) is the setup guide for each product.                         */
/*                                                                        */
/* CRTCMD CMD(APLLIB/SNDEMLCFG) PGM(*LIBL/SNDEMLB2)                       */
/*        SRCFILE(APLLIB/QSRC) SRCMBR(SNDEMLM2)                           */
/*        PMTOVRPGM(*LIBL/SNDEMLB2)                                       */
/*        HLPPNLGRP(*LIBL/SNDEMLP1) HLPID(SNDEMLCFG)                      */
/*                                                                        */
/* 2026-12-10  New.  Ticket 4403.                                         */

             CMD        PROMPT('Configure Send Email')

             PARM       KWD(BACKEND) TYPE(*CHAR) LEN(10) RSTD(*YES) +
                          MIN(1) VALUES(*CURL *RJS *KEYESMAIL *GUMBO) +
                          PROMPT('Send email with')
