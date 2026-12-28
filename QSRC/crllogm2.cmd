/* To build (BLDAPLC1 runs the same command):                          */
/*    CRTCMD CMD(APLLIB/CRLPURGE) PGM(APLLIB/CRLLOGB1)                 */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(CRLLOGM2) MSGF(QSYS/QCPFMSG)   */
/*          REPLACE(*YES)                                              */
   /*   Purge the curl email history: the log, the server conversation */
   /*   and the copies, by the days set with command CRLPRM. Schedule  */
   /*   it daily as a profile with *ALLOBJ (copy folders belong to     */
   /*   each email's sender). IT only.                                 */
   /*   2026-12-16  PGM and MSGF named with their library: runs with   */
   /*   APLLIB off the library list.                                   */
             CMD        PROMPT('Purge Curl Email History') TEXT(*CMDPMT)
