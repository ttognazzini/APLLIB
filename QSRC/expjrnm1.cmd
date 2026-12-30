/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/EXPJRN) PGM(APLLIB/EXPJRNB1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(EXPJRNM1)                      */
/*          HLPPNLGRP(APLLIB/EXPJRNP1) HLPID(EXPJRN)                   */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
             CMD        PROMPT('Export Journal Entries') +
                          TEXT(*CMDPMT) HLPID(EXPJRN) +
                          HLPPNLGRP(APLLIB/EXPJRNP1)
             PARM       KWD(OBJ) TYPE(OBJ) MIN(1) KEYPARM(*YES) +
                          PROMPT('Object')
             PARM       KWD(OBJTYPE) TYPE(*CHAR) LEN(10) RSTD(*YES) +
                          DFT(*FILE) VALUES(*FILE *DTAARA *DTAQ) +
                          PROMPT('Object type')
             PARM       KWD(MBR) TYPE(*NAME) LEN(10) DFT(*FIRST) +
                          SPCVAL((*FIRST) (*ALL)) PROMPT('Member')
             PARM       KWD(FROMDATE) TYPE(*CHAR) LEN(10) +
                          DFT(*CURRENT) CHOICE('*CURRENT, days +
                          back, or date') PROMPT('Starting date')
             PARM       KWD(FROMTIME) TYPE(*TIME) DFT(000000) +
                          CHOICE('Time (hhmmss)') +
                          PROMPT('Starting time')
             PARM       KWD(TODATE) TYPE(*CHAR) LEN(10) +
                          DFT(*CURRENT) CHOICE('*CURRENT, days +
                          back, or date') PROMPT('Ending date')
             PARM       KWD(TOTIME) TYPE(*TIME) DFT(235959) +
                          CHOICE('Time (hhmmss)') +
                          PROMPT('Ending time')
             PARM       KWD(OUTFILE) TYPE(OUTFILE) +
                          PROMPT('Output file')
             PARM       KWD(MBROPT) TYPE(*CHAR) LEN(10) RSTD(*YES) +
                          DFT(*REPLACE) VALUES(*REPLACE *ADD) +
                          PROMPT('Replace or add records')
             PARM       KWD(TPLFILE) TYPE(TPLFILE) DFT(*OBJ) +
                          SNGVAL((*OBJ)) PMTCTL(*PMTRQS) +
                          PROMPT('Template file')
             PARM       KWD(JRN) TYPE(JRN) DFT(*OBJ) +
                          SNGVAL((*OBJ)) PMTCTL(*PMTRQS) +
                          PROMPT('Journal')
             PARM       KWD(RCVRNG) TYPE(RCVRNG) DFT(*CURCHAIN) +
                          SNGVAL((*CURCHAIN) (*CURRENT)) +
                          PMTCTL(*PMTRQS) +
                          PROMPT('Range of journal receivers')
 OBJ:        QUAL       TYPE(*NAME) LEN(10) MIN(1) EXPR(*YES)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) EXPR(*YES) +
                          PROMPT('Library')
 OUTFILE:    QUAL       TYPE(*NAME) LEN(10) DFT(*DFT) +
                          SPCVAL((*DFT)) EXPR(*YES)
             QUAL       TYPE(*NAME) LEN(10) DFT(*USER) +
                          SPCVAL((*USER)) EXPR(*YES) +
                          PROMPT('Library')
 TPLFILE:    QUAL       TYPE(*NAME) LEN(10) MIN(1) EXPR(*YES)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) EXPR(*YES) +
                          PROMPT('Library')
 JRN:        QUAL       TYPE(*NAME) LEN(10) MIN(1) EXPR(*YES)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) EXPR(*YES) +
                          PROMPT('Library')
 RCVRNG:     ELEM       TYPE(FRMRCV) MIN(1) +
                          PROMPT('Starting journal receiver')
             ELEM       TYPE(TORCV) DFT(*CURRENT) +
                          SNGVAL((*CURRENT)) +
                          PROMPT('Ending journal receiver')
 FRMRCV:     QUAL       TYPE(*NAME) LEN(10) MIN(1) EXPR(*YES)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) EXPR(*YES) +
                          PROMPT('Library')
 TORCV:      QUAL       TYPE(*NAME) LEN(10) MIN(1) EXPR(*YES)
             QUAL       TYPE(*NAME) LEN(10) DFT(*LIBL) +
                          SPCVAL((*LIBL) (*CURLIB)) EXPR(*YES) +
                          PROMPT('Library')
