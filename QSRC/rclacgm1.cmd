/*-------------------------------------------------------------------*/
/*                                                                   */
/*  Compile options:                                                 */
/*                                                                   */
/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/RE) PGM(APLLIB/RCLACGC1) SRCFILE(APLLIB/QSRC)  */
/*          SRCMBR(RCLACGM1) HLPPNLGRP(APLLIB/RCLACGP1) HLPID(RE)      */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                           */
/*                                                                   */
/*-------------------------------------------------------------------*/
             CMD        PROMPT('Recalim Eligible ActGrp') +
                          TEXT(*CMDPMT) VLDCKR(*NONE) HLPID(RE) +
                          HLPPNLGRP(APLLIB/RCLACGP1)
