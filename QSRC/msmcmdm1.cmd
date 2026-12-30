/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/MSM) PGM(APLLIB/MSMCMDC1) SRCFILE(APLLIB/QSRC) */
/*          SRCMBR(MSMCMDM1) HLPPNLGRP(APLLIB/MSMCMDP1) HLPID(MSM)     */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
             CMD        PROMPT('Move Source Member') TEXT(*CMDPMT) +
                          HLPID(MSM) HLPPNLGRP(APLLIB/MSMCMDP1)
             PARM       KWD(SRCMBR) TYPE(*NAME) LEN(10) MIN(1) +
                          PROMPT('Source Member')
             PARM       KWD(SRCFLE) TYPE(*NAME) LEN(10) DFT(*SEARCH) +
                          SPCVAL((*SEARCH *SEARCH)) +
                          CHOICE('*SEARCH, Source File Name') +
                          PROMPT('Source File')
             PARM       KWD(SRCLIB) TYPE(*NAME) LEN(10) DFT(*SEARCH) +
                          SPCVAL((*SEARCH *SEARCH)) +
                          PROMPT('*SEARCH, Source Library')
             PARM       KWD(SERVER) TYPE(*CHAR) LEN(50) +
                          DFT(WINCHTST) PROMPT('Server ID, IP or Host name')
             PARM       KWD(USER) TYPE(*NAME) LEN(10) DFT(*DTAARA) +
                          SPCVAL((*DTAARA *DTAARA)) +
                          CHOICE('*DTAARA, User ID') +
                          PROMPT('FTP user ID')
             PARM       KWD(PASSWORD) TYPE(*CHAR) LEN(128) +
                          DFT(*DTAARA) SPCVAL((*DTAARA *DTAARA)) +
                          CASE(*MIXED) DSPINPUT(*NO) +
                          CHOICE('*DTAARA, Password') +
                          PROMPT('FTP password')
