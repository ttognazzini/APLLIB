/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/GETEML) PGM(APLLIB/GETEMLB1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(GETEMLM1)                      */
/*          HLPPNLGRP(APLLIB/GETEMLP1) HLPID(GETEML)                   */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
   /*   12/16/2026 Program and help named in APLLIB: runs with   */
   /*   APLLIB off the library list. Search index GETEML taken   */
   /*   out: there is no such object.                            */
             CMD        PROMPT('Get Email Address') ALLOW(*IPGM +
                          *BPGM) HLPPNLGRP(APLLIB/GETEMLP1) HLPID(GETEML)
             PARM       KWD(EMAIL) TYPE(*CHAR) LEN(50) RTNVAL(*YES) +
                          MIN(1) CHOICE('Variable *CHAR LEN(50)') +
                          PROMPT('CL Variable to Receive Address')
             PARM       KWD(USER) TYPE(*CHAR) LEN(10) DFT(' ') +
                          PROMPT('User to Find the Address Of')
