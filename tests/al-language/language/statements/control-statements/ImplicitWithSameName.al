// BC Documentation: https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/devenv-deprecating-with-statements-overview
// Scope: in-scope (Cloud-compatible)
// Fixtures used: none of the shared tables (procedures of the table and of the caller with the same name are under test)
// BC versions: 27.5+
//
// Area: the implicit `with Rec do` around the code of a page, a page extension and the OnRun trigger of a codeunit with
// TableNo. A bare name that both the record and the calling object have, by access of the table's procedure, by form of
// the call and by place of the code. Report data items: LT CJ Dataset Tests.

// local object: the access of its own procedures is under test
table 94671 "LT ImplWith Row"
{
    fields
    {
        field(1; "Entry No."; Integer) { }
        field(2; Result; Text[100]) { }
    }
    keys
    {
        key(PK; "Entry No.") { }
    }

    procedure Both(): Text
    begin
        exit('table');
    end;

    procedure BothWithParameter(Value: Integer): Text
    begin
        exit('table' + Format(Value));
    end;

    internal procedure BothInternal(): Text
    begin
        exit('table');
    end;

    protected procedure BothProtected(): Text
    begin
        exit('table');
    end;

    local procedure BothLocal(): Text
    begin
        exit('table');
    end;

    procedure NoteCaller()
    begin
        Result := 'table';
    end;

    procedure OnlyExt(): Text
    begin
        exit('table');
    end;

    local procedure OnlyExtLocal(): Text
    begin
        exit('table');
    end;
}

// local object: the access of its own procedures is under test
tableextension 94672 "LT ImplWith Row Ext" extends "LT ImplWith Row"
{
    procedure BothInExtension(): Text
    begin
        exit('table');
    end;
}

// local object: a codeunit with TableNo is the caller under test
codeunit 94672 "LT ImplWith Code"
{
    TableNo = "LT ImplWith Row";

    trigger OnRun()
    var
        Form: Text;
    begin
        Form := Rec.Result;
        case Form of
            'call':
                Rec.Result := Both();
            'no parentheses':
                Rec.Result := Both;
            'parameter':
                Rec.Result := BothWithParameter(5);
            'statement':
                NoteCaller();
            'extension':
                Rec.Result := BothInExtension();
            'internal':
                Rec.Result := BothInternal();
            'protected':
                Rec.Result := BothProtected();
            'local':
                Rec.Result := BothLocal();
            'built-in':
                Rec.Result := Format(Count());
            'this':
                Rec.Result := this.Both();
            'in procedure':
                Rec.Result := InProcedure();
        end;
    end;

    local procedure InProcedure(): Text
    begin
        exit(Both());
    end;

    local procedure Both(): Text
    begin
        exit('own');
    end;

    local procedure BothWithParameter(Value: Integer): Text
    begin
        exit('own' + Format(Value));
    end;

    local procedure BothInternal(): Text
    begin
        exit('own');
    end;

    local procedure BothProtected(): Text
    begin
        exit('own');
    end;

    local procedure BothLocal(): Text
    begin
        exit('own');
    end;

    local procedure BothInExtension(): Text
    begin
        exit('own');
    end;

    local procedure Count(): Integer
    begin
        exit(77);
    end;

    local procedure NoteCaller()
    begin
        Marked := true;
    end;

    var
        Marked: Boolean;
}

// local object: a page is the caller under test
page 94675 "LT ImplWith Page"
{
    PageType = Card;
    SourceTable = "LT ImplWith Row";

    layout
    {
        area(Content)
        {
            field(FromExpression; Both())
            {
                ApplicationArea = All;
            }
            field(FromTrigger; Found)
            {
                ApplicationArea = All;
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        Found := Both();
    end;

    procedure Calculate(Form: Text): Text
    begin
        case Form of
            'call':
                exit(Both());
            'no parentheses':
                exit(Both);
            'parameter':
                exit(BothWithParameter(5));
            'statement':
                begin
                    NoteCaller();
                    exit(Rec.Result);
                end;
            'extension':
                exit(BothInExtension());
            'internal':
                exit(BothInternal());
            'protected':
                exit(BothProtected());
            'local':
                exit(BothLocal());
            'built-in':
                exit(Format(Count()));
        end;
    end;

    local procedure Both(): Text
    begin
        exit('own');
    end;

    local procedure BothWithParameter(Value: Integer): Text
    begin
        exit('own' + Format(Value));
    end;

    local procedure BothInternal(): Text
    begin
        exit('own');
    end;

    local procedure BothProtected(): Text
    begin
        exit('own');
    end;

    local procedure BothLocal(): Text
    begin
        exit('own');
    end;

    local procedure BothInExtension(): Text
    begin
        exit('own');
    end;

    local procedure Count(): Integer
    begin
        exit(77);
    end;

    local procedure NoteCaller()
    begin
        Found := 'own';
    end;

    var
        Found: Text;
}

// local object: a page extension is the caller under test
pageextension 94676 "LT ImplWith Page Ext" extends "LT ImplWith Page"
{
    procedure CalculateInExtension(Form: Text): Text
    begin
        case Form of
            'call':
                exit(OnlyExt());
            'no parentheses':
                exit(OnlyExt);
            'local':
                exit(OnlyExtLocal());
        end;
    end;

    local procedure OnlyExt(): Text
    begin
        exit('own');
    end;

    local procedure OnlyExtLocal(): Text
    begin
        exit('own');
    end;
}

codeunit 94671 "LT ImplWith Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    [Test]
    procedure ImplicitWith_OnRun_Call_RunsTheTables()
    // CLAIM: in OnRun, call: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'call';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('table', Row.Result, 'OnRun_Call_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_OnRun_NoParentheses_RunsTheTables()
    // CLAIM: in OnRun, no parentheses: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'no parentheses';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('table', Row.Result, 'OnRun_NoParentheses_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_OnRun_Parameter_RunsTheTables()
    // CLAIM: in OnRun, parameter: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'parameter';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('table5', Row.Result, 'OnRun_Parameter_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_OnRun_Statement_RunsTheTables()
    // CLAIM: in OnRun, statement: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'statement';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('table', Row.Result, 'OnRun_Statement_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_OnRun_TableExtensionProcedure_RunsTheTables()
    // CLAIM: in OnRun, extension: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'extension';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('table', Row.Result, 'OnRun_TableExtensionProcedure_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_OnRun_InternalProcedure_RunsTheTables()
    // CLAIM: in OnRun, internal: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'internal';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('table', Row.Result, 'OnRun_InternalProcedure_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_OnRun_ProtectedProcedure_RunsTheOwn()
    // CLAIM: in OnRun, protected: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'protected';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('own', Row.Result, 'OnRun_ProtectedProcedure_RunsTheOwn');
    end;

    [Test]
    procedure ImplicitWith_OnRun_LocalProcedure_RunsTheOwn()
    // CLAIM: in OnRun, local: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'local';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('own', Row.Result, 'OnRun_LocalProcedure_RunsTheOwn');
    end;

    [Test]
    procedure ImplicitWith_OnRun_BuiltIn_RunsTheBuiltIn()
    // CLAIM: in OnRun, built-in: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'built-in';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('1', Row.Result, 'OnRun_BuiltIn_RunsTheBuiltIn');
    end;

    [Test]
    procedure ImplicitWith_OnRun_This_RunsTheOwn()
    // CLAIM: in OnRun, this: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'this';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('own', Row.Result, 'OnRun_This_RunsTheOwn');
    end;

    [Test]
    procedure ImplicitWith_OnRun_InProcedureOutsideOnRun_RunsTheOwn()
    // CLAIM: in OnRun, in procedure: the name is one of the record and of the codeunit.
    var
        Row: Record "LT ImplWith Row";
    begin
        Initialize();

        Row.Result := 'in procedure';
        Row.Insert();
        Codeunit.Run(Codeunit::"LT ImplWith Code", Row);

        Assert.AreEqual('own', Row.Result, 'OnRun_InProcedureOutsideOnRun_RunsTheOwn');
    end;

    [Test]
    procedure ImplicitWith_Page_Call_RunsTheTables()
    // CLAIM: in a page procedure, call: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('table', Caller.Calculate('call'), 'Page_Call_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_Page_NoParentheses_RunsTheTables()
    // CLAIM: in a page procedure, no parentheses: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('table', Caller.Calculate('no parentheses'), 'Page_NoParentheses_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_Page_Parameter_RunsTheTables()
    // CLAIM: in a page procedure, parameter: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('table5', Caller.Calculate('parameter'), 'Page_Parameter_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_Page_Statement_RunsTheTables()
    // CLAIM: in a page procedure, statement: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('table', Caller.Calculate('statement'), 'Page_Statement_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_Page_TableExtensionProcedure_RunsTheTables()
    // CLAIM: in a page procedure, extension: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('table', Caller.Calculate('extension'), 'Page_TableExtensionProcedure_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_Page_InternalProcedure_RunsTheTables()
    // CLAIM: in a page procedure, internal: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('table', Caller.Calculate('internal'), 'Page_InternalProcedure_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_Page_ProtectedProcedure_RunsTheOwn()
    // CLAIM: in a page procedure, protected: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('own', Caller.Calculate('protected'), 'Page_ProtectedProcedure_RunsTheOwn');
    end;

    [Test]
    procedure ImplicitWith_Page_LocalProcedure_RunsTheOwn()
    // CLAIM: in a page procedure, local: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('own', Caller.Calculate('local'), 'Page_LocalProcedure_RunsTheOwn');
    end;

    [Test]
    procedure ImplicitWith_Page_BuiltIn_RunsTheBuiltIn()
    // CLAIM: in a page procedure, built-in: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();

        Assert.AreEqual('1', Caller.Calculate('built-in'), 'Page_BuiltIn_RunsTheBuiltIn');
    end;

    [Test]
    procedure ImplicitWith_PageExtension_Call_RunsTheTables()
    // CLAIM: in a page extension, call: the name is one of the source record and of the extension.
    var
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Assert.AreEqual('table', Caller.CalculateInExtension('call'), 'PageExtension_Call_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_PageExtension_NoParentheses_RunsTheTables()
    // CLAIM: in a page extension, no parentheses: the name is one of the source record and of the extension.
    var
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Assert.AreEqual('table', Caller.CalculateInExtension('no parentheses'), 'PageExtension_NoParentheses_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_PageExtension_LocalProcedure_RunsTheOwn()
    // CLAIM: in a page extension, local: the name is one of the source record and of the extension.
    var
        Caller: Page "LT ImplWith Page";
    begin
        Initialize();

        Assert.AreEqual('own', Caller.CalculateInExtension('local'), 'PageExtension_LocalProcedure_RunsTheOwn');
    end;

    [Test]
    procedure ImplicitWith_Page_ControlExpression_RunsTheTables()
    // CLAIM: in the source expression of a control: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: TestPage "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();
        Caller.OpenView();

        Assert.AreEqual('table', Caller.FromExpression.Value(), 'Page_ControlExpression_RunsTheTables');
    end;

    [Test]
    procedure ImplicitWith_Page_PageTrigger_RunsTheTables()
    // CLAIM: in the OnAfterGetRecord trigger: the name is one of the source record and of the page.
    var
        Row: Record "LT ImplWith Row";
        Caller: TestPage "LT ImplWith Page";
    begin
        Initialize();

        Row.Insert();
        Caller.OpenView();

        Assert.AreEqual('table', Caller.FromTrigger.Value(), 'Page_PageTrigger_RunsTheTables');
    end;

    local procedure Initialize()
    var
        Row: Record "LT ImplWith Row";
    begin
        Cleanup.DeleteAll();
        Row.DeleteAll();
    end;

    var
        Assert: Codeunit Assert;
        Cleanup: Codeunit ALTFixtureCleanup;
}
