/*-------------------------------------------------------------------*/
/*                                                                   */
/*  Compile options:                                                 */
/*                                                                   */
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/CHGUSR) PGM(APLLIB/CHGUSRB1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(CHGUSRM1)                      */
/*          HLPPNLGRP(APLLIB/CHGUSRP1) HLPID(CHGUSR)                   */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
/*                                                                   */
/*-------------------------------------------------------------------*/
             CMD        PROMPT('Change Jobs User') TEXT(*CMDPMT) +
                          HLPID(*CMD) HLPPNLGRP(APLLIB/CHGUSRP1)

             PARM       KWD(USER) TYPE(*NAME) LEN(10) DFT(' ') +
                          PROMPT(USER)
