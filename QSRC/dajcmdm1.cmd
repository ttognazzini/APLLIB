/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/DAJ) PGM(APLLIB/DAJCMDC1) SRCFILE(APLLIB/QSRC) */
/*          SRCMBR(DAJCMDM1) MSGF(QSYS/QCPFMSG) REPLACE(*YES)          */
 /*                                                    */
             CMD        PROMPT('Display Active Jobs')
             PARM       KWD(SBS) TYPE(*CHAR) LEN(10) DFT(*ALL) MIN(0) +
                          PROMPT('Subsystem name:')
