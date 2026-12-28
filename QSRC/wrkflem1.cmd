/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/WRKFLE) PGM(APLLIB/WRKFLED1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(WRKFLEM1) MSGF(QSYS/QCPFMSG)   */
/*          REPLACE(*YES)                                              */
             CMD        PROMPT('Work with All PF''s')

             PARM       KWD(SEARCH) TYPE(*CHAR) LEN(30) +
                          PROMPT('Search, File/Desc/...')
