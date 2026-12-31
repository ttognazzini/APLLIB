**Free
// Remote Output Queues - Retrieve Output Queue Information API (QSPROUTQ), format OUTQ0100
// Copied into RMTOTQB2 (loads the list) and RMTOTQB0 (runs the options), so both read a queue the same way.

Dcl-Pr QSPROUTQ ExtPgm('QSYS/QSPROUTQ');
  receiver LikeDs(outq0100);
  receiverLength Int(10) Const;
  format Char(8) Const;
  outqNameLib Char(20) Const; // queue, then library
  errorCode LikeDs(apiErrorDs);
End-Pr;

// The positions are the API's own. A queue with no started writer has a blank writer name and status; a queue
// that sends nothing to another system has a blank remote system.
Dcl-Ds outq0100 Qualified;
  nbrFiles    Int(10)   Pos(93);
  status      Char(10)  Pos(97);
  writer      Char(10)  Pos(107);
  writerSts   Char(10)  Pos(133);
  text        Char(50)  Pos(153);
  remoteSys   Char(255) Pos(218);
  writerType  Char(1)   Pos(817);
  remotePrtQ  Char(255) Pos(819);
  lastByte    Char(1)   Pos(1110);
End-Ds;

// Bytes provided is not 0, so an API error comes back here (bytesAvail > 0) and sends no message
Dcl-Ds apiErrorDs Qualified;
  bytesProv  Int(10) Inz(%size(apiErrorDs));
  bytesAvail Int(10) Inz(0);
  msgId      Char(7);
  reserved   Char(1);
  msgDta     Char(240);
End-Ds;
