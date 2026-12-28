/* WRKRMTOUTQ - Work with remote output queues.                           */
/*              Program RMTOTQC1, help RMTOTQPM.                          */
/*                                                                        */
/* Lists the output queues that send their spooled files to another       */
/* system (they have a remote system), with the state of each queue and   */
/* its writer.  Options start, hold, release and end the writer and work  */
/* with the queue.  OUTPUT(*PRINT), or the command run in batch, prints   */
/* the list through the APLLIB output options instead.                    */
/*                                                                        */
/* To build (BLDAPLC1 runs the same command):                             */
/*    CRTCMD CMD(APLLIB/WRKRMTOUTQ) PGM(APLLIB/RMTOTQC1)                  */
/*          SRCFILE(APLLIB/QSRC) SRCMBR(RMTOTQM1)                         */
/*          HLPPNLGRP(APLLIB/RMTOTQPM) HLPID(WRKRMTOUTQ)                  */
/*          MSGF(QSYS/QCPFMSG) REPLACE(*YES)                              */
/* The program and help are named with their library, so the command      */
/* works in jobs without APLLIB in the library list.                      */

             CMD        PROMPT('Work with Remote Output Queues')

             PARM       KWD(OUTQ) TYPE(QUAL) PROMPT('Output queue')

             PARM       KWD(OUTPUT) TYPE(*CHAR) LEN(6) RSTD(*YES) +
                          DFT(*) VALUES(* *PRINT) PROMPT('Output')

 QUAL:       QUAL       TYPE(*GENERIC) LEN(10) DFT(*ALL) SPCVAL((*ALL)) +
                          CHOICE('Name, generic*, *ALL')
             QUAL       TYPE(*NAME) LEN(10) DFT(*ALL) SPCVAL((*ALL) +
                          (*LIBL) (*CURLIB)) +
                          CHOICE('Name, *ALL, *LIBL, *CURLIB') +
                          PROMPT('Library')
