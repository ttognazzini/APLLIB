   /*   CRTCMD CMD(APLLIB/CRLPURGE) PGM(APLLIB/CRLLOGB1)               */
   /*          SRCFILE(APLLIB/QSRC) SRCMBR(CRLLOGM2) REPLACE(*YES)     */
   /*   Purge the curl email history: the log, the server conversation */
   /*   and the copies, by the days set with command CRLPRM. Schedule  */
   /*   it daily as a profile with *ALLOBJ (copy folders belong to     */
   /*   each email's sender). IT only.                                 */
             CMD        PROMPT('Purge Curl Email History') TEXT(*CMDPMT)
