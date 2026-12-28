/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/PGMMST) PGM(APLLIB/PGMMSTD1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(PGMMSTM1) MSGF(QSYS/QCPFMSG)   */
/*          REPLACE(*YES)                                              */
             CMD        PROMPT('Program Master Maintenance') +
                          TEXT(*CMDPMT)
