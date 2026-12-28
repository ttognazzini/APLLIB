/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/DSPFLE) PGM(APLLIB/DSPFLED1)                   */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(DSPFLEM1) MSGF(QSYS/QCPFMSG)   */
/*          REPLACE(*YES)                                              */
/*    CRTCMD CMD(APLLIB/FMS) PGM(APLLIB/DSPFLED1) SRCFILE(APLLIB/QSRC) */
/*          SRCMBR(DSPFLEM1) MSGF(QSYS/QCPFMSG) REPLACE(*YES)          */
/*    CRTCMD CMD(APLLIB/FSM) PGM(APLLIB/DSPFLED1) SRCFILE(APLLIB/QSRC) */
/*          SRCMBR(DSPFLEM1) MSGF(QSYS/QCPFMSG) REPLACE(*YES)          */
/*                                                   */
/* Also create as FSM to work with the xSM commands  */
             CMD        PROMPT('Display File Fields')
             PARM       KWD(FILE) TYPE(QUAL) MIN(1) PROMPT('File')
 QUAL:       QUAL       TYPE(*NAME) MIN(1) EXPR(*YES)
             QUAL       TYPE(*NAME) DFT(*LIBL) SPCVAL((*LIBL) +
                          (*CURLIB)) EXPR(*YES) PROMPT('Library')
