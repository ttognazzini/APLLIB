**Free
// Curl Email History - a filter's date and time as a timestamp.
// Copied into CRLLOGDZ (to check what was typed) and CRLLOGD1 (to filter the list), so both read it the same way.
//   date: 2026-12-08, *TODAY, or *TODAY-n for n days ago; blank with a time means today
//   time: 14:30 or 1430; blank means the start of the day (side F, Sent From) or its end (side T, Sent To)
// Both blank: *loval (F) or *hival (T), which filter nothing.
// Returns what is wrong, starting with "time" when it is the time, or '' when they are good.
Dcl-Proc FilterTimestamp;
  Dcl-Pi *n Varchar(100);
    dateText Char(10) Const;
    timeText Char(5) Const;
    side Char(1) Const;
    result Timestamp;
  End-Pi;
  Dcl-S day Date(*ISO);
  Dcl-S days Int(10);
  Dcl-S work Varchar(10);
  Dcl-S hours Int(10);
  Dcl-S minutes Int(10);
  Dcl-S isoText Char(10);

  If dateText = '' and timeText = '';
    If side = 'F';
      result = *loval;
    Else;
      result = *hival;
    EndIf;
    Return '';
  EndIf;

  // the day
  work = %trim(dateText);
  If work = '' or %upper(work) = '*TODAY';
    day = %date();
  ElseIf %upper(%subst(work:1:%min(%len(work):7))) = '*TODAY-' and %len(work) > 7
         and %check('0123456789':%subst(work:8)) = 0 and %len(work) <= 11;
    days = %int(%subst(work:8));
    day = %date() - %days(days);
  Else;
    isoText = work;
    Test(de) *ISO isoText;
    If %error or %len(work) <> 10;
      Return 'the date is not like 2026-12-08, *TODAY or *TODAY-7.';
    EndIf;
    day = %date(isoText:*ISO);
  EndIf;

  // the time, to the minute
  work = %scanrpl(':':'':%trim(timeText));
  If work = '';
    If side = 'F';
      result = %timestamp(%char(day:*ISO) + '-00.00.00.000000');
    Else;
      result = %timestamp(%char(day:*ISO) + '-23.59.59.999999');
    EndIf;
    Return '';
  EndIf;
  If %len(work) <> 4 or %check('0123456789':work) > 0;
    Return 'time is not like 14:30.';
  EndIf;
  hours = %int(%subst(work:1:2));
  minutes = %int(%subst(work:3:2));
  If hours > 23 or minutes > 59;
    Return 'time is not like 14:30.';
  EndIf;
  If side = 'F';
    result = %timestamp(%char(day:*ISO) + '-' + %subst(work:1:2) + '.' + %subst(work:3:2) + '.00.000000');
  Else;
    result = %timestamp(%char(day:*ISO) + '-' + %subst(work:1:2) + '.' + %subst(work:3:2) + '.59.999999');
  EndIf;
  Return '';

End-Proc;
