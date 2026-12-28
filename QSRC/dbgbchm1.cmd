/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/DBGBCH) PGM(APLLIB/DBGBCHB1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(DBGBCHM1)                      */
/*          HLPPNLGRP(APLLIB/DBGBCHP1) HLPID(DBGBCH)                   */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */

             CMD        PROMPT('Start Debug for Batch Job') +
                          TEXT(*CMDPMT) HLPID(DBGBCH) +
                          HLPPNLGRP(APLLIB/DBGBCHP1)
             PARM       KWD(USRPRF) TYPE(*NAME) LEN(10) +
                          DFT(*CURRENT) SPCVAL((*CURRENT *CURRENT)) +
                          PROMPT('User Profile:')
