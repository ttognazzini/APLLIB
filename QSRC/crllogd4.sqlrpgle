**Free
Ctl-Opt Option(*SrcStmt:*nounref) DftActGrp(*No) ActGrp(*Caller) BndDir('APLLIB/APLLIB') Main(Main);

// Curl Email History - Send Again
// Sends a logged email again with SNDCURLEML, as a new email with its own log row whose Resend Of is this one.
//   6=Resend starts with the email's own To and Cc addresses.
//   7=Forward starts with the user's own address (command GETEML, which each system points at its own list of
//   addresses), and no Cc.
// Either way the addresses can be changed before Enter sends it.
// What is sent, with the same subject, From address, message type and server:
//   1. the copy SNDCURLEML kept of the message and attachments (Keep Copies in command CRLPRM), or else
//   2. the original files, while they are all still there (a blocked email has no copy, 12/09), with the message
//      text from the log when it was typed on the command (MSG).
// Otherwise it cannot be sent again, and the message says why. The copy folder belongs to the email's sender,
// so someone else needs *ALLOBJ to read it.
// 2026-12-09  For SNDEML's SNDCURLEML changes: the full address and attachment lists come from log table CRLLGI
//             (the log row holds only what fits); 6=Resend also sends to its Bcc addresses and keeps its
//             Reply-To; attachments keep the name they were shown under; ATTACH is now (path name) entries.

Dcl-F CRLLOGF4 WORKSTN InfDS(dspDs) UsrOpn;

/Copy APLLIB/QSRC,BASFNCV1PR // prototypes for all #$ procedures
/Copy APLLIB/QSRC,APLSRVV1PR // prototypes for $ procedures used for template programs
/Copy QSRC,CRLLOGD4_@ // auto generated data structures for field attribute fields
/Copy QSRC,CRLLOGD4PR // Always include the prototype for the current program

Dcl-Pr QCMDEXC ExtPgm('QCMDEXC');
  command Char(32702) Const Options(*VarSize);
  length Packed(15:5) Const;
End-Pr;

Dcl-C MAX_ADDRESSES 300; // TOADDR, CCADDR and BCCADDR on SNDCURLEML take 300 each
Dcl-C MAX_ATTACHMENTS 50; // ATTACH takes 50
Dcl-C MAX_COMMAND 32702; // QCMDEXC

// the user's email address: APLLIB command GETEML's program
Dcl-Pr GetEmailAddress ExtPgm('GETEMLB1');
  address Char(50);
  user Char(10);
End-Pr;

// can the file be read?
Dcl-Pr access Int(10) ExtProc('access');
  path Pointer Value Options(*String);
  mode Int(10) Value;
End-Pr;
Dcl-C R_OK 4;

Dcl-S pmrCrlLogIdn Like(APLDCT.CrlLogIdn);
Dcl-S option like(APLDCT.option);
Dcl-S sent Ind; // the email has been sent again: the screen only shows the result now
Dcl-S canSend Ind; // there is something to send: a copy, the original files, or a message in the log
Dcl-S whyNot Varchar(256); // why it cannot be sent again
Dcl-S protectDta Ind;

// The logged email, in full: the screen shows only part of the long values
Dcl-Ds email Qualified;
  subject Varchar(256);
  toList Varchar(2048);
  ccList Varchar(2048);
  fromAddress Varchar(60);
  server Varchar(100);
  messageType Char(5);
  messagePath Varchar(256);
  message Varchar(5000);
  attachmentCount Packed(3:0);
  copyPath Varchar(100);
  replyTo Varchar(256);
  // every address, from CRLLGI (or the log row's list, for an email logged before CRLLGI)
  fullTo Varchar(80000);
  fullCc Varchar(80000);
  fullBcc Varchar(80000);
End-Ds;
Dcl-S shownTo Char(330); // the To and Cc as first shown, to tell whether they were changed
Dcl-S shownCc Char(220);

// What is sent: the message file in the copy, or else the message text from the log, and the copied attachments
Dcl-S messageFile Varchar(300);
Dcl-S messageText Varchar(5000);
Dcl-S attachments Varchar(600) Dim(MAX_ATTACHMENTS);
Dcl-S attachmentNames Varchar(128) Dim(MAX_ATTACHMENTS); // blank: its own file name
Dcl-S attachmentCount Int(10);

Exec SQL Set Option Commit = *none, UsrPrf = *owner, DatFmt = *ISO, DynUsrPrf = *owner, CloSQLCsr = *endmod;

// Main program loop
Dcl-Proc Main;
  Dcl-Pi *n ExtPgm('CRLLOGD4');
    pmr1CrlLogIdn Like(APLDCT.CrlLogIdn) Const;
    pmrOption Like(APLDCT.option) Const;
    pmrKeyPressed Like(keyPressed);
  End-Pi;

  pmrCrlLogIdn = pmr1CrlLogIdn;
  option = pmrOption;

  $securityDs = $Security(psDsPgmNam:psDsUsrPrf:option);
  If not $securityDs.allowed;
    #$SNDMSG('Not authorized to program');
    Return;
  EndIf;

  InitializeProgram();

  DoU keyPressed = 'F3' or keyPressed = 'F12';
    DisplayScreen();

    If not $ValidKeyPressed(keyPressed:fncDs);
      $ErrorMessage('APL0001':keyPressed);
      iter;
    ElseIf keyPressed = 'F3'; // F3=Exit
      Leave;
    ElseIf keyPressed = 'F12'; // F12=Cancel
      Leave;
    ElseIf sent; // after the send, Enter goes back
      Leave;
    ElseIf ValidateScreen(); // Validate screen entry
      iter;
    Else;
      SendAgain();
    EndIf;
  EndDo;

  pmrKeyPressed = keyPressed;
  Close CRLLOGF4;

End-Proc;


// Display Screen
// *** Do not change anything in here ***
Dcl-Proc DisplayScreen;

  Write MSGCTL;

  outRowScr = outRow;
  outColScr = outCol;

  Exfmt SCREEN;

  keyPressed = $ReturnKey(dspDs.key);

  outRow = csrRow;
  outCol = csrCol;

  $ClearMessages();

  SetAttributes();

End-Proc;


// Set Field Attributes
Dcl-Proc SetAttributes;

  If protectDta;
    FldAtrDta = *allx'A2';    // @PrWht
  Else;
    Clear FldAtrDta;
  EndIf;

End-Proc;


// Validate screen
Dcl-Proc ValidateScreen;
  Dcl-Pi *n Ind;
  End-Pi;
  Dcl-S Error Ind;
  Dcl-S list Varchar(256) Dim(MAX_ADDRESSES);
  Dcl-S count Int(10);
  Dcl-S problem Varchar(256);

  Error = *off;

  If not canSend;
    $ErrorMessage('':'This email cannot be sent again: ' + whyNot:Error);
    Return Error;
  EndIf;

  problem = Addresses(ToAddresses():list:count);
  If problem <> '';
    $ErrorMessage('':'To: ' + problem:Error:toAdr1@:'toAdr1':outRow:outCol:psDsPgmNam:toAdr2@:toAdr3@);
  ElseIf count = 0;
    $ErrorMessage('':'Enter at least one To address.':Error:toAdr1@:'toAdr1':outRow:outCol:psDsPgmNam);
  EndIf;

  problem = Addresses(CcAddresses():list:count);
  If problem <> '';
    $ErrorMessage('':'Cc: ' + problem:Error:ccAdr1@:'ccAdr1':outRow:outCol:psDsPgmNam:ccAdr2@);
  EndIf;

  Return Error;

End-Proc;


// The To addresses: the screen's, or the whole logged list when they were not changed and it did not fit
Dcl-Proc ToAddresses;
  Dcl-Pi *n Varchar(80000);
  End-Pi;

  // the three lines run on into each other, so an address cut by the end of a line joins up again
  If toAdr1 + toAdr2 + toAdr3 = shownTo and option = '6';
    Return email.fullTo;
  EndIf;
  Return toAdr1 + toAdr2 + toAdr3;

End-Proc;


// The Cc addresses, the same way
Dcl-Proc CcAddresses;
  Dcl-Pi *n Varchar(80000);
  End-Pi;

  If ccAdr1 + ccAdr2 = shownCc and option = '6';
    Return email.fullCc;
  EndIf;
  Return ccAdr1 + ccAdr2;

End-Proc;


// Split a list of addresses at blanks, commas and semicolons, and check each with #$VEML2.
// Returns what is wrong, or '' when every address is good.
Dcl-Proc Addresses;
  Dcl-Pi *n Varchar(256);
    text Varchar(80000) Const;
    list Varchar(256) Dim(MAX_ADDRESSES);
    count Int(10);
  End-Pi;
  Dcl-S work Varchar(80001);
  Dcl-S address Varchar(2048);
  Dcl-S start Int(10);
  Dcl-S stop Int(10);
  Dcl-S reason Varchar(50);

  count = 0;
  work = %xlate(',;':'  ':text) + ' ';
  start = 1;
  DoW start <= %len(work);
    If %subst(work:start:1) = ' ';
      start += 1;
      Iter;
    EndIf;
    stop = %scan(' ':work:start);
    address = %subst(work:start:stop - start);
    If %len(address) > 256;
      Return %subst(address:1:60) + '... - longer than 256 characters.';
    EndIf;
    reason = %trim(#$VEML2(address));
    If reason <> '';
      Return address + ' - ' + reason;
    EndIf;
    count += 1;
    If count > MAX_ADDRESSES;
      Return 'more than ' + %char(MAX_ADDRESSES) + ' addresses.';
    EndIf;
    list(count) = address;
    start = stop;
  EndDo;

  Return '';

End-Proc;


// Send the email again with SNDCURLEML, then show the result from the new log row
Dcl-Proc SendAgain;
  Dcl-S command Varchar(100000);
  Dcl-S list Varchar(256) Dim(MAX_ADDRESSES);
  Dcl-S count Int(10);
  Dcl-S i Int(10);
  Dcl-S failed Ind;
  Dcl-S newId Like(APLDCT.CrlLogIdn);
  Dcl-S newStatus Char(1);
  Dcl-S newError Varchar(1000);
  Dcl-S statusText Varchar(20);

  Addresses(ToAddresses():list:count);
  command = 'SNDCURLEML TOADDR(';
  For i = 1 To count;
    command += Quoted(list(i)) + ' ';
  EndFor;
  command = %trimr(command) + ') SUBJECT(' + Quoted(email.subject) + ')';

  Addresses(CcAddresses():list:count);
  If count > 0;
    command += ' CCADDR(';
    For i = 1 To count;
      command += Quoted(list(i)) + ' ';
    EndFor;
    command = %trimr(command) + ')';
  EndIf;

  // 6=Resend goes to its Bcc addresses again, and keeps its Reply-To; a forward doesn't
  If option = '6' and email.fullBcc <> '';
    Addresses(email.fullBcc:list:count);
    If count > 0;
      command += ' BCCADDR(';
      For i = 1 To count;
        command += Quoted(list(i)) + ' ';
      EndFor;
      command = %trimr(command) + ')';
    EndIf;
  EndIf;
  If option = '6' and email.replyTo <> '';
    command += ' REPLYTO(' + Quoted(email.replyTo) + ')';
  EndIf;

  If messageFile <> '';
    command += ' MSGSTMF(' + Quoted(messageFile) + ')';
  ElseIf messageText <> '';
    command += ' MSG(' + Quoted(messageText) + ')';
  EndIf;
  command += ' MSGTYPE(' + %trim(email.messageType) + ')';

  // each attachment is (path name), the name left off when it is the file's own
  If attachmentCount > 0;
    command += ' ATTACH(';
    For i = 1 To attachmentCount;
      command += '(' + Quoted(attachments(i));
      If attachmentNames(i) <> '';
        command += ' ' + Quoted(attachmentNames(i));
      EndIf;
      command += ') ';
    EndFor;
    command = %trimr(command) + ')';
  EndIf;

  If email.fromAddress <> '';
    command += ' FROMADDR(' + Quoted(email.fromAddress) + ')';
  EndIf;
  If email.server <> '';
    command += ' SMTPHOST(' + Quoted(email.server) + ')';
  EndIf;
  command += ' RESENDOF(' + %char(pmrCrlLogIdn) + ')';
  If %len(command) > MAX_COMMAND;
    $ErrorMessage('':'Too many addresses to send again from here (the command would be ' +
                  %char(%len(command)) + ' characters, more than ' + %char(MAX_COMMAND) + ').');
    Return;
  EndIf;

  // SNDCURLEML ends with an escape message when the email is not sent; the log row says why
  failed = *off;
  Monitor;
    QCMDEXC(command:%len(command));
  On-Error;
    failed = *on;
  EndMon;

  Clear newId;
  Exec SQL
    Select CrlLogIdn, EmlSts, ErrMsg Into :newId, :newStatus, :newError
    From CRLLOG
    Where OrgLogIdn = :pmrCrlLogIdn and CrtUsr = USER
    Order By CrlLogIdn desc
    Fetch First Row Only;

  If newId = 0 and failed;
    $ErrorMessage('':'Not sent, and nothing was logged. The job log says why (SNDCURLEML).');
  ElseIf newId = 0;
    $ErrorMessage('':'Sent, but nothing was logged.');
    sent = *on;
  ElseIf newStatus = 'A';
    $ErrorMessage('':'Sent. Its log id is ' + %char(newId) + '. Press Enter to go back.');
    sent = *on;
  Else;
    Exec SQL Select coalesce(max(EnmDes), :newStatus) Into :statusText From DCTVAL
             Where (DctNme, FldNme, EnmVal) = ('APLDCT', 'EMLSTS', :newStatus);
    $ErrorMessage('':'Not sent (' + %trim(statusText) + ', log id ' + %char(newId) + '): ' +
                  %subst(newError:1:%min(%len(newError):190)));
  EndIf;

  // once sent, the screen only shows the result
  If sent;
    protectDta = *on;
    SetAttributes();
  EndIf;

End-Proc;


// A value quoted for a command string
Dcl-Proc Quoted;
  Dcl-Pi *n Varchar(10012);
    value Varchar(5000) Const;
  End-Pi;

  Return '''' + %scanrpl('''':'''''':value) + '''';

End-Proc;


// Find what can be sent: the copy of the message and attachments, else the original files (with the message
// text from the log when it was typed on the command). Sets msgSrc for the screen, and whyNot when it can't.
Dcl-Proc FindWhatToSend;
  Dcl-S copyProblem Varchar(256);
  Dcl-S originalProblem Varchar(256);

  canSend = *off;
  whyNot = '';

  If email.copyPath <> '';
    copyProblem = ReadCopy();
    If copyProblem = '';
      msgSrc = 'The copy kept in ' + email.copyPath;
      canSend = *on;
      Return;
    EndIf;
  EndIf;

  originalProblem = UseOriginals();
  If originalProblem = '';
    canSend = *on;
    Return;
  EndIf;

  // neither: say why in words, the copy's reason first
  If copyProblem <> '';
    whyNot = copyProblem + ' ' + originalProblem;
  Else;
    whyNot = 'no copy was kept (Keep Copies was No, or it was blocked before sending). ' + originalProblem;
  EndIf;
  msgSrc = 'Nothing: ' + whyNot;

End-Proc;


// The copy: message.txt or message.html, and each attachment in a numbered folder of its own.
// Returns what is wrong with it, or '' when it has everything.
Dcl-Proc ReadCopy;
  Dcl-Pi *n Varchar(256);
  End-Pi;
  Dcl-S path Varchar(600);
  Dcl-S rest Varchar(600);
  Dcl-S slash Int(10);
  Dcl-S number Int(10);
  Dcl-S found Varchar(600) Dim(MAX_ATTACHMENTS);
  Dcl-S i Int(10);
  Dcl-S problem Varchar(256);

  Clear messageFile;
  Clear messageText;
  Clear attachments;
  Clear attachmentNames; // a copy is kept under the name it was shown as
  attachmentCount = 0;

  Exec SQL Declare CopyCrs Cursor For
    Select cast(PATH_NAME as Varchar(600) CCSID 37)
    From Table(QSYS2.IFS_OBJECT_STATISTICS(START_PATH_NAME => :email.copyPath,
                                           SUBTREE_DIRECTORIES => 'YES', OBJECT_TYPE_LIST => '*STMF'));
  Exec SQL Open CopyCrs;
  If sqlState > '02';
    problem = 'its copy in ' + email.copyPath + ' cannot be read: only its sender, or a user with *ALLOBJ, can.';
  Else;
    DoW 1 = 1;
      Exec SQL Fetch CopyCrs Into :path;
      If sqlState <> '00000' and sqlState <> '01004';
        If sqlState > '02';
          problem = 'its copy in ' + email.copyPath + ' cannot be read: only its sender, or a user with +
                     *ALLOBJ, can.';
        EndIf;
        Leave;
      EndIf;
      rest = %subst(path:%len(email.copyPath) + 2);
      slash = %scan('/':rest);
      If rest = 'message.txt' or rest = 'message.html';
        messageFile = path;
      ElseIf slash > 1 and %check('0123456789':%subst(rest:1:slash - 1)) = 0;
        number = %int(%subst(rest:1:slash - 1));
        If number >= 1 and number <= MAX_ATTACHMENTS;
          found(number) = path;
        EndIf;
      EndIf;
    EndDo;
    Exec SQL Close CopyCrs;
  EndIf;
  For i = 1 To MAX_ATTACHMENTS;
    If found(i) <> '';
      attachmentCount += 1;
      attachments(attachmentCount) = found(i);
    EndIf;
  EndFor;

  If problem <> '';
    Return problem;
  ElseIf messageFile = '';
    Return 'its copy in ' + email.copyPath + ' is gone (the purge removes copies after the Copy Days in +
            command CRLPRM).';
  ElseIf attachmentCount < email.attachmentCount;
    Return 'its copy in ' + email.copyPath + ' has ' + %char(attachmentCount) + ' of its ' +
           %char(email.attachmentCount) + ' attachments.';
  EndIf;
  Return '';

End-Proc;


// The original files the email was sent from, while they are all still there and can be read: the message file
// (or the message text from the log when it was typed on the command) and the attachments, whose paths the log
// keeps separated by ", ". Returns what is wrong, or '' when they can be sent; then msgSrc says what is used.
Dcl-Proc UseOriginals;
  Dcl-Pi *n Varchar(256);
  End-Pi;
  Dcl-S list Varchar(2600);
  Dcl-S path Varchar(600);
  Dcl-S name Varchar(128);
  Dcl-S comma Int(10);
  Dcl-S fullList Varchar(2600);
  Dcl-S fromItems Ind;

  Clear messageFile;
  Clear messageText;
  Clear attachments;
  Clear attachmentNames;
  attachmentCount = 0;

  If email.messagePath <> '';
    If access(%trim(email.messagePath):R_OK) <> 0;
      Return 'Its message file ' + email.messagePath + ' is gone too, or cannot be read.';
    EndIf;
    messageFile = email.messagePath;
  ElseIf email.message <> '';
    messageText = email.message;
  Else;
    Return 'The log has no message for it.';
  EndIf;

  // the attachments and their shown names from CRLLGI; an email logged before CRLLGI has only AtaLst
  If email.attachmentCount > 0;
    fromItems = *off;
    Exec SQL Declare AtaCrs Cursor For
      Select ItmVal, trim(AtaNme) From CRLLGI
      Where CrlLogIdn = :pmrCrlLogIdn and ItmTyp = 'A' Order By SeqNbr;
    Exec SQL Open AtaCrs;
    DoW sqlState < '02';
      Exec SQL Fetch AtaCrs Into :path, :name;
      If sqlState >= '02';
        Leave;
      EndIf;
      fromItems = *on;
      If attachmentCount < MAX_ATTACHMENTS;
        If access(path:R_OK) <> 0;
          Exec SQL Close AtaCrs;
          Return 'Its attachment ' + path + ' is gone too, or cannot be read.';
        EndIf;
        attachmentCount += 1;
        attachments(attachmentCount) = path;
        attachmentNames(attachmentCount) = name;
      EndIf;
    EndDo;
    Exec SQL Close AtaCrs;
  EndIf;

  If email.attachmentCount > 0 and not fromItems;
    Exec SQL Select AtaLst Into :fullList From CRLLOG Where CrlLogIdn = :pmrCrlLogIdn;
    list = fullList;
    DoW list <> '';
      comma = %scan(', ':list);
      If comma = 0;
        path = %trim(list);
        list = '';
      Else;
        path = %trim(%subst(list:1:comma - 1));
        list = %subst(list:comma + 2);
      EndIf;
      If path <> '' and attachmentCount < MAX_ATTACHMENTS;
        If access(path:R_OK) <> 0;
          Return 'Its attachment ' + path + ' is gone too, or cannot be read.';
        EndIf;
        attachmentCount += 1;
        attachments(attachmentCount) = path;
      EndIf;
    EndDo;
    If attachmentCount < email.attachmentCount;
      Return 'The log has only ' + %char(attachmentCount) + ' of its ' + %char(email.attachmentCount) +
             ' attachment paths.';
    EndIf;
  EndIf;

  If messageFile <> '' or attachmentCount > 0;
    msgSrc = 'The original files, still where it was first sent from (no copy was kept)';
  Else;
    msgSrc = 'The message text in the log (no copy was kept; it had no attachments)';
  EndIf;
  Return '';

End-Proc;


// Initialization subroutine
Dcl-Proc InitializeProgram;
  Dcl-S userEmail Char(50);
  Dcl-S user Char(10);
  Dcl-S status Varchar(20);

  If not %open(CRLLOGF4);
    Open CRLLOGF4;
  EndIf;

  callStk = 'MAIN';
  pgmNme = psdsPgmNam;

  fncDs = $GetFunctionKeys(psdsPgmNam:option:*omit:132);
  fncKeys = $NextFunctionKeys(fncDs);

  sent = *off;
  protectDta = *off;

  Clear email;
  Exec SQL
    Select l.SbjTxt, l.TorLst, l.CcrLst, trim(l.FrmEml), l.EmlSvr, l.MsgTyp, l.MsgPth, l.EmlBdy, l.AtaCnt,
           l.CpyPth, coalesce(sts.EnmDes, l.EmlSts), l.RpyEml
    Into :email.subject, :email.toList, :email.ccList, :email.fromAddress, :email.server, :email.messageType,
         :email.messagePath, :email.message, :email.attachmentCount, :email.copyPath, :status, :email.replyTo
    From CRLLOG l
    left join DCTVAL as sts on (sts.DctNme,sts.fldNme,sts.enmVal) = ('APLDCT','EMLSTS',l.EmlSts)
    Where l.CrlLogIdn = :pmrCrlLogIdn;
  If sqlState >= '02';
    $ErrorMessage('':'There is no email with this log id: it may have been purged.');
  EndIf;

  email.fullTo = Items('T');
  If email.fullTo = '';
    email.fullTo = email.toList;
  EndIf;
  email.fullCc = Items('C');
  If email.fullCc = '';
    email.fullCc = email.ccList;
  EndIf;
  email.fullBcc = Items('B');

  logIdn = pmrCrlLogIdn;
  stsDes = status;
  sbjTxt = email.subject;
  frmEml = email.fromAddress;
  emlSvr = email.server;
  If emlSvr = '';
    emlSvr = 'This system''s server (command CRLPRM)';
  EndIf;
  ataCnt = email.attachmentCount;
  Exec SQL Select substring(AtaLst, 1, 104), substring(AtaLst, 105, 110) Into :ataLst, :ataLst2
           From CRLLOG Where CrlLogIdn = :pmrCrlLogIdn;

  // 6=Resend starts with the email's own addresses, 7=Forward with the user's
  Clear toAdr1;
  Clear toAdr2;
  Clear toAdr3;
  Clear ccAdr1;
  Clear ccAdr2;
  If option = '7';
    mde = 'Forward';
    user = psdsUsrPrf;
    Clear userEmail;
    Monitor;
      GetEmailAddress(userEmail:user);
    On-Error;
      Clear userEmail;
    EndMon;
    toAdr1 = userEmail;
    If userEmail = '';
      $ErrorMessage('':'Your email address was not found (command GETEML): type the address to send it to.');
    EndIf;
  Else;
    mde = 'Resend';
    shownTo = email.fullTo;
    toAdr1 = %subst(shownTo:1:110);
    toAdr2 = %subst(shownTo:111:110);
    toAdr3 = %subst(shownTo:221:110);
    shownCc = email.fullCc;
    ccAdr1 = %subst(shownCc:1:110);
    ccAdr2 = %subst(shownCc:111:110);
    If %len(email.fullTo) > %size(shownTo) or %len(email.fullCc) > %size(shownCc);
      $ErrorMessage('':'Not every address fits on the screen. Unless you change them, all of them get it again.');
    ElseIf email.fullBcc <> '';
      $ErrorMessage('':'It also goes again to its Bcc addresses, which are not shown.');
    EndIf;
  EndIf;
  shownTo = toAdr1 + toAdr2 + toAdr3;
  shownCc = ccAdr1 + ccAdr2;

  FindWhatToSend();
  If not canSend;
    protectDta = *on;
    $ErrorMessage('':'This email cannot be sent again: ' + whyNot);
  EndIf;

  $GetFieldLocation(psdsPgmNam:'TOADR1':outRow:outCol);

  SetAttributes();

End-Proc;


// The addresses of one kind (T To, C Cc, B Bcc) from log table CRLLGI, separated by ", ".
// '' when there are none, or the email was logged before CRLLGI.
Dcl-Proc Items;
  Dcl-Pi *n Varchar(80000);
    itemType Char(1) Const;
  End-Pi;
  Dcl-S result Varchar(80000);
  Dcl-S address Varchar(512);

  Exec SQL Declare ItmCrs Cursor For
    Select ItmVal From CRLLGI Where CrlLogIdn = :pmrCrlLogIdn and ItmTyp = :itemType Order By SeqNbr;
  Exec SQL Open ItmCrs;
  DoW sqlState < '02';
    Exec SQL Fetch ItmCrs Into :address;
    If sqlState >= '02';
      Leave;
    EndIf;
    If result <> '';
      result += ', ';
    EndIf;
    result += %trim(address);
  EndDo;
  Exec SQL Close ItmCrs;
  Return result;

End-Proc;
