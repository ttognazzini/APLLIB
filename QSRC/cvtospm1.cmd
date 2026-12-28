/**************************************************************************/
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/CVTOSPEC) PGM(APLLIB/CVTOSPB1)                 */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(CVTOSPM1)                      */
/*          VLDCKR(APLLIB/CVTOSPB2) HLPPNLGRP(APLLIB/CVTOSPP1)         */
/*          HLPID(CVTOSPEC) MSGF(QSYS/QCPFMSG) REPLACE(*YES)           */
/**************************************************************************/
             CMD        PROMPT('Convert O Specs to PRTF') +
                          VLDCKR(APLLIB/CVTOSPB2) HLPID(CVTOSPEC) +
                          HLPPNLGRP(APLLIB/CVTOSPP1)

             PARM       KWD(PRTFMBR) TYPE(*NAME) MIN(1) PROMPT('DDS +
                          member to generate')

             PARM       KWD(PRTFSRCFIL) TYPE(PRTFSRCFIL) +
                          PROMPT('Source file')
 PRTFSRCFIL: QUAL       TYPE(*NAME) DFT(QDDSSRC) SPCVAL((QDDSSRC))
             QUAL       TYPE(*NAME) DFT(*LIBL) SPCVAL((*LIBL)) +
                          PROMPT('Library')

             PARM       KWD(RPGMBR) TYPE(*NAME) MIN(1) PROMPT('RPGLE4 +
                          source member')

             PARM       KWD(RPGSRCFIL) TYPE(RPGSRCFIL) +
                          PROMPT('Source file')
 RPGSRCFIL:  QUAL       TYPE(*NAME) DFT(QRPGLESRC)
             QUAL       TYPE(*NAME) DFT(*LIBL) SPCVAL((*LIBL)) +
                          PROMPT('Library')

             PARM       KWD(USEREFFLD) TYPE(*CHAR) LEN(4) RSTD(*YES) +
                          DFT(*NO) VALUES(*YES *NO) PROMPT('Use +
                          REFFLD field references')
