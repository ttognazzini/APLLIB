**Free
// Remote Output Queues - the output queues to list, as SQL conditions on QSYS2.OUTPUT_QUEUE_INFO (alias q).
// Copied into RMTOTQD1 (the list) and RMTOTQB1 (the report), so both select the same queues.
//   name: a queue name, a generic name (ABC*) or *ALL
//   library: a library name, *ALL, *LIBL (the job's library list) or *CURLIB (the job's current library)
// Returns ' and ...' for each one given, or '' for *ALL.
Dcl-Proc QueueWhere;
  Dcl-Pi *n Varchar(400);
    name Char(10) Const;
    library Char(10) Const;
  End-Pi;
  Dcl-S where Varchar(400);
  Dcl-S value Varchar(12);

  value = %scanrpl('''':'''''':%trim(name));
  If value = '' or value = '*ALL';
  ElseIf %subst(value:%len(value):1) = '*';
    where += ' and q.Output_Queue_Name like ''' + %subst(value:1:%len(value) - 1) + '%''';
  Else;
    where += ' and q.Output_Queue_Name = ''' + value + '''';
  EndIf;

  value = %scanrpl('''':'''''':%trim(library));
  If value = '' or value = '*ALL';
  ElseIf value = '*LIBL';
    where += ' and q.Output_Queue_Library_Name in (select l.System_Schema_Name from QSYS2.Library_List_Info l)';
  ElseIf value = '*CURLIB';
    where += ' and q.Output_Queue_Library_Name in +
               (select l.System_Schema_Name from QSYS2.Library_List_Info l where l.Type = ''CURRENT'')';
  Else;
    where += ' and q.Output_Queue_Library_Name = ''' + value + '''';
  EndIf;

  Return where;

End-Proc;
