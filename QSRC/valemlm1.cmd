/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/VALEML) PGM(APLLIB/VALEMLB1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(VALEMLM1)                      */
/*          HLPPNLGRP(APLLIB/VALEMLP1) HLPID(VALEML)                   */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
   /*   12/16/2026 Program and help named in APLLIB: runs with */
   /*   APLLIB off the library list.                           */
             CMD        PROMPT('Validate Email Address') ALLOW(*IPGM +
                          *BPGM) HLPID(VALEML) HLPPNLGRP(APLLIB/VALEMLP1)
             PARM       KWD(EMAIL) TYPE(*CHAR) LEN(50) PROMPT('Email +
                          Address to Validate')
             PARM       KWD(PASS) TYPE(*CHAR) LEN(1) RTNVAL(*YES) +
                          PROMPT('Variable to Return Status')
