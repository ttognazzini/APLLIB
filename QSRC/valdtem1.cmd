/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/VALDTE) PGM(APLLIB/VALDTEC1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(VALDTEM1)                      */
/*          HLPPNLGRP(APLLIB/VALDTEP1) HLPID(VALDTE)                   */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
 /* 2026-12-17  Program and help named APLLIB/: runs without APLLIB on the library list */
             CMD        PROMPT('Validate Date (YYYYMMDD)') +
                          ALLOW(*IPGM *BPGM) HLPID(VALDTE) +
                          HLPPNLGRP(APLLIB/VALDTEP1)
             PARM       KWD(DATE) TYPE(*DEC) LEN(8) PROMPT('Date +
                          Field to Validate')
             PARM       KWD(PASS) TYPE(*CHAR) LEN(1) RTNVAL(*YES) +
                          PROMPT('Variable to Return Date Status')
