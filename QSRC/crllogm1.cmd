/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/CRLLOG) PGM(APLLIB/CRLLOGD1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(CRLLOGM1) MSGF(QSYS/QCPFMSG)   */
/*          REPLACE(*YES)                                              */
   /*   Curl email history: every email SNDCURLEML tried to send, with */
   /*   view, resend and forward. IT only: grant *USE on the command   */
   /*   and programs to IT, *PUBLIC *EXCLUDE.                          */
             CMD        PROMPT('Curl Email History') TEXT(*CMDPMT)
