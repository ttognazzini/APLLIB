/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/DSPURL) PGM(APLLIB/DSPURLC1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(DSPURLM1) MSGF(QSYS/QCPFMSG)   */
/*          REPLACE(*YES)                                              */
/*                                                   */
             CMD        PROMPT('Display URL in Users Browser')
             PARM       KWD(URL) TYPE(*CHAR) LEN(499) MIN(1) +
                          EXPR(*YES) PROMPT('URL to Display')
