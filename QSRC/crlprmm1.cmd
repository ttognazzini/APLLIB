/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/CRLPRM) PGM(APLLIB/CRLPRMD1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(CRLPRMM1) MSGF(QSYS/QCPFMSG)   */
/*          REPLACE(*YES)                                              */
   /*   Curl email parameters: one row per system plus *DEFAULT, read  */
   /*   by SNDCURLEML. IT only: grant *USE on the command and programs */
   /*   to IT, *PUBLIC *EXCLUDE.                                       */
             CMD        PROMPT('Curl Email Parameters') TEXT(*CMDPMT)
