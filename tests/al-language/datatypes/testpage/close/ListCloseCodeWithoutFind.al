// BC Documentation: https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/testpage/testpage-close-method
// Scope: in-scope (Cloud-compatible)
// Fixtures used: Probe Observer (codeunit 69160), SH Trace (codeunit 53001)
// BC versions: 27.5+
//
// Area: which rows a List and a Worksheet with OnQueryClosePage and OnClosePage read while they close, over table rows and over a temporary
// source that OnOpenPage fills, without OnFindRecord and OnNextRecord. PnF06FindListMoves.al has the lists whose triggers serve the rows.
// Each route leaves the page on another row of its 60: as opened, after a read-on, and back on the top row held or on the first row.
// Result: a close reads the row the page stands on again once the test has moved the page, then both triggers follow on that row. Without a
// move nothing is read, nor after Last on a List; a Worksheet reads the last row. Close and OK are alike, and so are both sources.
// local object: the source, the page type and the close triggers of the pages are what is under test
table 70124 "TP Close Code Row"
{
    DataClassification = CustomerContent;

    fields
    {
        field(1; "No."; Integer) { }
    }

    keys
    {
        key(PK; "No.") { Clustered = true; }
    }
}

page 70124 "TP Close PlainList"
{
    PageType = List;
    SourceTable = "TP Close Code Row";
    ApplicationArea = All;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field("No."; Rec."No.") { }
            }
        }
    }

    var
        Log: Codeunit "SH Trace";

    trigger OnAfterGetRecord()
    begin
        Log.Add('R' + Format(Rec."No."));
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    begin
        Log.Add('Q' + Format(Rec."No."));
        exit(true);
    end;

    trigger OnClosePage()
    begin
        Log.Add('C' + Format(Rec."No."));
    end;
}

page 70125 "TP Close PlainSheet"
{
    PageType = Worksheet;
    SourceTable = "TP Close Code Row";
    ApplicationArea = All;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field("No."; Rec."No.") { }
            }
        }
    }

    var
        Log: Codeunit "SH Trace";

    trigger OnAfterGetRecord()
    begin
        Log.Add('R' + Format(Rec."No."));
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    begin
        Log.Add('Q' + Format(Rec."No."));
        exit(true);
    end;

    trigger OnClosePage()
    begin
        Log.Add('C' + Format(Rec."No."));
    end;
}

page 70126 "TP Close TempList"
{
    PageType = List;
    SourceTable = "TP Close Code Row";
    SourceTableTemporary = true;
    ApplicationArea = All;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field("No."; Rec."No.") { }
            }
        }
    }

    var
        Log: Codeunit "SH Trace";

    trigger OnOpenPage()
    var
        i: Integer;
    begin
        for i := 1 to 60 do begin
            Rec."No." := i;
            Rec.Insert();
        end;
        Rec.FindFirst();
    end;

    trigger OnAfterGetRecord()
    begin
        Log.Add('R' + Format(Rec."No."));
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    begin
        Log.Add('Q' + Format(Rec."No."));
        exit(true);
    end;

    trigger OnClosePage()
    begin
        Log.Add('C' + Format(Rec."No."));
    end;
}

page 70127 "TP Close TempSheet"
{
    PageType = Worksheet;
    SourceTable = "TP Close Code Row";
    SourceTableTemporary = true;
    ApplicationArea = All;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            repeater(Rows)
            {
                field("No."; Rec."No.") { }
            }
        }
    }

    var
        Log: Codeunit "SH Trace";

    trigger OnOpenPage()
    var
        i: Integer;
    begin
        for i := 1 to 60 do begin
            Rec."No." := i;
            Rec.Insert();
        end;
        Rec.FindFirst();
    end;

    trigger OnAfterGetRecord()
    begin
        Log.Add('R' + Format(Rec."No."));
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    begin
        Log.Add('Q' + Format(Rec."No."));
        exit(true);
    end;

    trigger OnClosePage()
    begin
        Log.Add('C' + Format(Rec."No."));
    end;
}

codeunit 70124 "TP Close Code Without Find"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Observer: Codeunit "Probe Observer";
        Log: Codeunit "SH Trace";

    local procedure Initialize()
    var
        Row: Record "TP Close Code Row";
        i: Integer;
    begin
        Observer.Discard();
        Row.DeleteAll();
        for i := 1 to 60 do begin
            Row."No." := i;
            Row.Insert();
        end;
        Log.Reset();
        Log.SetSeparator(' ', true);
    end;

    [Test]
    procedure PlainList_AsOpened_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, '');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_AsOpened_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, '');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_Last_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'L');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '60');
        Observer.Expect('close', 'Q60 C60');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_Last_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'L');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '60');
        Observer.Expect('close', 'Q60 C60');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_Next_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'N');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '2');
        Observer.Expect('close', 'R2 Q2 C2');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_Next_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'N');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '2');
        Observer.Expect('close', 'R2 Q2 C2');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_LastThenFirst_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'LF');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_LastThenFirst_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'LF');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_ReadOn_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, PadStr('', 25, 'N'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '26');
        Observer.Expect('close', 'R26 Q26 C26');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_ReadOn_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, PadStr('', 25, 'N'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '26');
        Observer.Expect('close', 'R26 Q26 C26');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_ReadOnAndBack_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, PadStr('', 25, 'N') + PadStr('', 20, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '6');
        Observer.Expect('close', 'R6 Q6 C6');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_ReadOnAndBack_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, PadStr('', 25, 'N') + PadStr('', 20, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '6');
        Observer.Expect('close', 'R6 Q6 C6');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_ReadOnToFirst_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, PadStr('', 45, 'N') + PadStr('', 45, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_ReadOnToFirst_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, PadStr('', 45, 'N') + PadStr('', 45, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_TopRowHeldStepUp_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'G' + PadStr('', 21, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_TopRowHeldStepUp_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'G' + PadStr('', 21, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_ReadOnStepUp_Close()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'G' + PadStr('', 19, 'N') + PadStr('', 40, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure PlainList_ReadOnStepUp_Ok()
    var
        P: TestPage "TP Close PlainList";
    begin
        Initialize();
        P.OpenView();
        WalkPlainList(P, 'G' + PadStr('', 19, 'N') + PadStr('', 40, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_AsOpened_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, '');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_AsOpened_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, '');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_Last_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'L');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '60');
        Observer.Expect('close', 'R60 Q60 C60');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_Last_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'L');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '60');
        Observer.Expect('close', 'R60 Q60 C60');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_Next_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'N');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '2');
        Observer.Expect('close', 'R2 Q2 C2');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_Next_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'N');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '2');
        Observer.Expect('close', 'R2 Q2 C2');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_LastThenFirst_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'LF');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_LastThenFirst_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'LF');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_ReadOn_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, PadStr('', 25, 'N'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '26');
        Observer.Expect('close', 'R26 Q26 C26');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_ReadOn_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, PadStr('', 25, 'N'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '26');
        Observer.Expect('close', 'R26 Q26 C26');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_ReadOnAndBack_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, PadStr('', 25, 'N') + PadStr('', 20, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '6');
        Observer.Expect('close', 'R6 Q6 C6');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_ReadOnAndBack_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, PadStr('', 25, 'N') + PadStr('', 20, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '6');
        Observer.Expect('close', 'R6 Q6 C6');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_ReadOnToFirst_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, PadStr('', 45, 'N') + PadStr('', 45, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_ReadOnToFirst_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, PadStr('', 45, 'N') + PadStr('', 45, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_TopRowHeldStepUp_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'G' + PadStr('', 21, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_TopRowHeldStepUp_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'G' + PadStr('', 21, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_ReadOnStepUp_Close()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'G' + PadStr('', 19, 'N') + PadStr('', 40, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure PlainSheet_ReadOnStepUp_Ok()
    var
        P: TestPage "TP Close PlainSheet";
    begin
        Initialize();
        P.OpenView();
        WalkPlainSheet(P, 'G' + PadStr('', 19, 'N') + PadStr('', 40, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_AsOpened_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, '');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_AsOpened_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, '');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_Last_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'L');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '60');
        Observer.Expect('close', 'Q60 C60');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_Last_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'L');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '60');
        Observer.Expect('close', 'Q60 C60');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_Next_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'N');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '2');
        Observer.Expect('close', 'R2 Q2 C2');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_Next_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'N');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '2');
        Observer.Expect('close', 'R2 Q2 C2');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_LastThenFirst_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'LF');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_LastThenFirst_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'LF');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_ReadOn_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, PadStr('', 25, 'N'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '26');
        Observer.Expect('close', 'R26 Q26 C26');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_ReadOn_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, PadStr('', 25, 'N'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '26');
        Observer.Expect('close', 'R26 Q26 C26');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_ReadOnAndBack_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, PadStr('', 25, 'N') + PadStr('', 20, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '6');
        Observer.Expect('close', 'R6 Q6 C6');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_ReadOnAndBack_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, PadStr('', 25, 'N') + PadStr('', 20, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '6');
        Observer.Expect('close', 'R6 Q6 C6');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_ReadOnToFirst_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, PadStr('', 45, 'N') + PadStr('', 45, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_ReadOnToFirst_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, PadStr('', 45, 'N') + PadStr('', 45, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_TopRowHeldStepUp_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'G' + PadStr('', 21, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_TopRowHeldStepUp_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'G' + PadStr('', 21, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_ReadOnStepUp_Close()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'G' + PadStr('', 19, 'N') + PadStr('', 40, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure TempList_ReadOnStepUp_Ok()
    var
        P: TestPage "TP Close TempList";
    begin
        Initialize();
        P.OpenView();
        WalkTempList(P, 'G' + PadStr('', 19, 'N') + PadStr('', 40, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_AsOpened_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, '');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_AsOpened_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, '');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_Last_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'L');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '60');
        Observer.Expect('close', 'R60 Q60 C60');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_Last_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'L');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '60');
        Observer.Expect('close', 'R60 Q60 C60');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_Next_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'N');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '2');
        Observer.Expect('close', 'R2 Q2 C2');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_Next_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'N');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '2');
        Observer.Expect('close', 'R2 Q2 C2');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_LastThenFirst_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'LF');
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_LastThenFirst_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'LF');
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_ReadOn_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, PadStr('', 25, 'N'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '26');
        Observer.Expect('close', 'R26 Q26 C26');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_ReadOn_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, PadStr('', 25, 'N'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '26');
        Observer.Expect('close', 'R26 Q26 C26');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_ReadOnAndBack_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, PadStr('', 25, 'N') + PadStr('', 20, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '6');
        Observer.Expect('close', 'R6 Q6 C6');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_ReadOnAndBack_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, PadStr('', 25, 'N') + PadStr('', 20, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '6');
        Observer.Expect('close', 'R6 Q6 C6');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_ReadOnToFirst_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, PadStr('', 45, 'N') + PadStr('', 45, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_ReadOnToFirst_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, PadStr('', 45, 'N') + PadStr('', 45, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '1');
        Observer.Expect('close', 'R1 Q1 C1');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_TopRowHeldStepUp_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'G' + PadStr('', 21, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_TopRowHeldStepUp_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'G' + PadStr('', 21, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_ReadOnStepUp_Close()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'G' + PadStr('', 19, 'N') + PadStr('', 40, 'P'));
        P.Close();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    [Test]
    procedure TempSheet_ReadOnStepUp_Ok()
    var
        P: TestPage "TP Close TempSheet";
    begin
        Initialize();
        P.OpenView();
        WalkTempSheet(P, 'G' + PadStr('', 19, 'N') + PadStr('', 40, 'P'));
        P.OK().Invoke();
        Observer.Observe('close', Log.Take());
        Observer.Expect('row', '9');
        Observer.Expect('close', 'R9 Q9 C9');
        Observer.Verify();
    end;

    /// N = Next, P = Previous, F = First, L = Last, G = GoToKey of row 30; then notes the row and empties the log.
    local procedure WalkPlainList(var P: TestPage "TP Close PlainList"; Moves: Text)
    var
        i: Integer;
    begin
        for i := 1 to StrLen(Moves) do
            case Moves[i] of
                'N':
                    P.Next();
                'P':
                    P.Previous();
                'F':
                    P.First();
                'L':
                    P.Last();
                'G':
                    P.GoToKey(30);
            end;
        Observer.Observe('row', P."No.".Value());
        Log.Take();
    end;

    /// N = Next, P = Previous, F = First, L = Last, G = GoToKey of row 30; then notes the row and empties the log.
    local procedure WalkPlainSheet(var P: TestPage "TP Close PlainSheet"; Moves: Text)
    var
        i: Integer;
    begin
        for i := 1 to StrLen(Moves) do
            case Moves[i] of
                'N':
                    P.Next();
                'P':
                    P.Previous();
                'F':
                    P.First();
                'L':
                    P.Last();
                'G':
                    P.GoToKey(30);
            end;
        Observer.Observe('row', P."No.".Value());
        Log.Take();
    end;

    /// N = Next, P = Previous, F = First, L = Last, G = GoToKey of row 30; then notes the row and empties the log.
    local procedure WalkTempList(var P: TestPage "TP Close TempList"; Moves: Text)
    var
        i: Integer;
    begin
        for i := 1 to StrLen(Moves) do
            case Moves[i] of
                'N':
                    P.Next();
                'P':
                    P.Previous();
                'F':
                    P.First();
                'L':
                    P.Last();
                'G':
                    P.GoToKey(30);
            end;
        Observer.Observe('row', P."No.".Value());
        Log.Take();
    end;

    /// N = Next, P = Previous, F = First, L = Last, G = GoToKey of row 30; then notes the row and empties the log.
    local procedure WalkTempSheet(var P: TestPage "TP Close TempSheet"; Moves: Text)
    var
        i: Integer;
    begin
        for i := 1 to StrLen(Moves) do
            case Moves[i] of
                'N':
                    P.Next();
                'P':
                    P.Previous();
                'F':
                    P.First();
                'L':
                    P.Last();
                'G':
                    P.GoToKey(30);
            end;
        Observer.Observe('row', P."No.".Value());
        Log.Take();
    end;
}
