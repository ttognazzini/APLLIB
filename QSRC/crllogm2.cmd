   /*   CRTCMD CMD(APLLIB/CRLPURGE) PGM(APLLIB/CRLLOGB1)               */
   /*          SRCFILE(APLLIB/QSRC) SRCMBR(CRLLOGM2) REPLACE(*YES)     */
   /*          MSGF(QSYS/QCPFMSG)                                       */
   /*   Purge the curl email history: the log, the server conversation */
   /*   and the copies, by the days set with command CRLPRM. Schedule  */
   /*   it daily as a profile with *ALLOBJ (copy folders belong to     */
   /*   each email's sender). IT only.                                 */
   /*   2026-12-16  PGM and MSGF named with their library: runs with   */
   /*   APLLIB off the library list.                                   */
             CMD        PROMPT('Purge Curl Email History') TEXT(*CMDPMT)
