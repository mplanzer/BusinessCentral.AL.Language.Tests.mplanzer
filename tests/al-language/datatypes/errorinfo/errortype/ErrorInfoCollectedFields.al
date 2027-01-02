// BC Documentation: https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/record/record-testfield-joker-errorinfo-method
// Scope: in-scope (Cloud-compatible)
// Fixtures used: Probe Observer, ALT Universal
// Area: what an ErrorInfo holds after TestField or FieldError collected it, for Record and FieldRef, with and without a value,
//   Internal and Client, with and without a Message, with each property given alone: which fields the call fills and which it keeps.
//   Then the error at the end of a scope that holds two errors or one of FieldError, the DataClassification of the variable after a
//   raise, a collection in a page trigger and in a page background task, the forms of a text that SystemId takes, and Callstack of an
//   ErrorInfo that was not collected.
// See also: corpus:"ERR ErrorInfo Histories" (the id by history), corpus:"LT EIP Internal Props" (the id by property set).
// Not covered: a background session (the CI runner has a test isolation, which refuses StartSession); string functions on the
//   Callstack of an ErrorInfo that was not collected (they raise a .NET exception).
// BC versions: 27, 28, 29

// local object: a page with code of its own, a collection in a page trigger is under test
page 77568 "ERR ErrorInfo Collect Page"
{
    PageType = Card;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            field(Shown; Shown)
            {
                ApplicationArea = All;
            }
        }
    }
    actions
    {
        area(Processing)
        {
            action(CollectOne)
            {
                ApplicationArea = All;

                trigger OnAction()
                var
                    Worker: Codeunit "ERR ErrorInfo Collect Worker";
                begin
                    Shown := Worker.CollectedMessage();
                end;
            }
        }
    }

    var
        Shown: Text;
}

// local object: the worker of a page background task, whose session is under test
codeunit 77569 "ERR ErrorInfo Collect Worker"
{
    trigger OnRun()
    var
        Results: Dictionary of [Text, Text];
    begin
        Results.Add('collected', CollectedMessage());
        if not TryRaise() then
            Results.Add('raised', GetLastErrorText());
        if not TryLeave() then
            Results.Add('end', GetLastErrorText());
        if not TryBackslash() then
            Results.Add('client', GetLastErrorText());
        Page.SetBackgroundTaskResult(Results);
    end;

    procedure InternalError(Collectible: Boolean) EI: ErrorInfo
    begin
        EI.Message('internal');
        EI.ErrorType(ErrorType::Internal);
        EI.Collectible(Collectible);
    end;

    [ErrorBehavior(ErrorBehavior::Collect)]
    procedure CollectedMessage(): Text
    begin
        Error(InternalError(true));
        exit(GetCollectedErrors(true).Get(1).Message);
    end;

    [TryFunction]
    local procedure TryRaise()
    begin
        Error(InternalError(false));
    end;

    [TryFunction]
    local procedure TryBackslash()
    begin
        Error('one\two');
    end;

    [TryFunction]
    local procedure TryLeave()
    begin
        Leave();
    end;

    [ErrorBehavior(ErrorBehavior::Collect)]
    local procedure Leave()
    begin
        Error(InternalError(true));
    end;
}

codeunit 77568 "ERR ErrorInfo Collected Fields"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Observer: Codeunit "Probe Observer";
        Worker: Codeunit "ERR ErrorInfo Collect Worker";
        CidLbl: Label 'Correlation ID: ', Locked = true;
        EmptyIdLbl: Label '00000000-0000-0000-0000-000000000000', Locked = true;
        GuidLbl: Label '{6F9619FF-8B86-D011-B42D-00C04FC964FF}', Locked = true;
        NotShownLbl: Label 'Message not shown because the NavBaseException constructor was used without privacy classification', Locked = true;

    local procedure Initialize()
    var
        Cleanup: Codeunit ALTFixtureCleanup;
    begin
        Cleanup.Initialize();
        Clear(Observer);
    end;

    // An equals sign, because the observer blanks the id after a colon. The empty id stays, any other one is 'new id'.
    local procedure Shape(T: Text): Text
    var
        P: Integer;
    begin
        P := StrPos(T, CidLbl);
        if P = 0 then
            exit(T);
        if CopyStr(T, P + StrLen(CidLbl), 36) = EmptyIdLbl then
            exit(CopyStr(T, 1, P - 1) + 'Correlation ID=' + CopyStr(T, P + StrLen(CidLbl)));
        exit(CopyStr(T, 1, P - 1) + 'Correlation ID=new id of ' + Format(StrLen(T) - P - StrLen(CidLbl) + 1) + ' characters');
    end;

    local procedure PropertyName(Property: Integer): Text
    begin
        case Property of
            0:
                exit('nothing');
            1:
                exit('DetailedMessage');
            2:
                exit('TableId');
            3:
                exit('FieldNo');
            4:
                exit('TableId and FieldNo');
            5:
                exit('RecordId');
            6:
                exit('TableId, FieldNo and RecordId');
            7:
                exit('SystemId');
            8:
                exit('PageNo');
            9:
                exit('DataClassification');
        end;
    end;

    local procedure Make(Type: ErrorType; WithMessage: Boolean; Property: Integer) EI: ErrorInfo
    var
        OtherRow: Record "ALT Universal";
    begin
        if WithMessage then
            EI.Message('message');
        EI.ErrorType(Type);
        EI.Collectible(true);
        OtherRow."Entry No." := 9;
        case Property of
            1:
                EI.DetailedMessage('detail');
            2:
                EI.TableId(18);
            3:
                EI.FieldNo(9);
            4:
                begin
                    EI.TableId(18);
                    EI.FieldNo(9);
                end;
            5:
                EI.RecordId(OtherRow.RecordId);
            6:
                begin
                    EI.TableId(18);
                    EI.FieldNo(9);
                    EI.RecordId(OtherRow.RecordId);
                end;
            7:
                EI.SystemId('{6F9619FF-8B86-D011-B42D-00C04FC964FF}');
            8:
                EI.PageNo(22);
            9:
                EI.DataClassification(DataClassification::SystemMetadata);
        end;
    end;

    // The row has Entry No. 1 and an empty Text Field.
    local procedure Call(Way: Integer; var EI: ErrorInfo)
    var
        Row: Record "ALT Universal";
        RecRef: RecordRef;
        FldRef: FieldRef;
    begin
        Row."Entry No." := 1;
        RecRef.GetTable(Row);
        FldRef := RecRef.Field(Row.FieldNo("Text Field"));
        case Way of
            0:
                Row.TestField("Text Field", EI);
            1:
                Row.TestField("Text Field", 'x', EI);
            2:
                FldRef.TestField(EI);
            3:
                FldRef.TestField('x', EI);
            4:
                Row.FieldError("Text Field", EI);
            5:
                FldRef.FieldError(EI);
        end;
    end;

    [ErrorBehavior(ErrorBehavior::Collect)]
    local procedure Collected(Way: Integer; EI: ErrorInfo): ErrorInfo
    begin
        Call(Way, EI);
        exit(GetCollectedErrors(true).Get(1));
    end;

    local procedure ObserveCollected(Type: ErrorType; Way: Integer; WithMessage: Boolean)
    var
        EI: ErrorInfo;
        Property: Integer;
    begin
        for Property := 0 to 9 do begin
            EI := Collected(Way, Make(Type, WithMessage, Property));
            Observer.Observe(PropertyName(Property) + ': message', Shape(EI.Message));
            Observer.Observe(PropertyName(Property) + ': fields', EI.DetailedMessage + ' | ' + Format(EI.TableId) + ' | ' + Format(EI.FieldNo) + ' | ' + Format(EI.PageNo) + ' | ' + Format(EI.RecordId) + ' | ' + Format(EI.SystemId) + ' | ' + Format(EI.DataClassification));
        end;
    end;

    [TryFunction]
    local procedure TryError(var EI: ErrorInfo)
    begin
        Error(EI);
    end;

    [TryFunction]
    local procedure TryCall(Way: Integer; var EI: ErrorInfo)
    begin
        Call(Way, EI);
    end;

    [ErrorBehavior(ErrorBehavior::Collect)]
    local procedure LeaveTwo(First: ErrorInfo; Second: ErrorInfo)
    begin
        Error(First);
        Error(Second);
    end;

    [ErrorBehavior(ErrorBehavior::Collect)]
    local procedure LeaveOne(Way: Integer; EI: ErrorInfo)
    begin
        Call(Way, EI);
    end;

    local procedure ObserveLastError(Name: Text)
    begin
        Observer.Observe(Name + ' text', Shape(GetLastErrorText()));
        Observer.Observe(Name + ' code', GetLastErrorCode());
        Observer.Observe(Name + ' redacted', GetLastErrorText(true));
    end;

    local procedure Empty(T: Text): Boolean
    begin
        exit(T = '');
    end;

    [Test]
    procedure InternalErrorInfo_TestField_WithMessage_CollectedFields()
    // CLAIM: TestField with an Internal ErrorInfo with a Message collects the generic text with the empty id, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 0, true);
        Observer.Expect('nothing: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('nothing: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('SystemId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('PageNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DataClassification: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_TestField_NoMessage_CollectedFields()
    // CLAIM: TestField with an Internal ErrorInfo without a Message collects the generic text with the empty id, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 0, false);
        Observer.Expect('nothing: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('nothing: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('SystemId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('PageNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DataClassification: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_TestFieldValue_WithMessage_CollectedFields()
    // CLAIM: TestField with a value with an Internal ErrorInfo with a Message collects the generic text with the empty id, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 1, true);
        Observer.Expect('nothing: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('nothing: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('SystemId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('PageNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DataClassification: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_TestFieldValue_NoMessage_CollectedFields()
    // CLAIM: TestField with a value with an Internal ErrorInfo without a Message collects the generic text with the empty id, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 1, false);
        Observer.Expect('nothing: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('nothing: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('SystemId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('PageNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DataClassification: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_FieldRefTestField_WithMessage_CollectedFields()
    // CLAIM: FieldRef.TestField with an Internal ErrorInfo with a Message collects the generic text with the empty id, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 2, true);
        Observer.Expect('nothing: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('nothing: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('SystemId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('PageNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DataClassification: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_FieldRefTestField_NoMessage_CollectedFields()
    // CLAIM: FieldRef.TestField with an Internal ErrorInfo without a Message collects the generic text with the empty id, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 2, false);
        Observer.Expect('nothing: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('nothing: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('SystemId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('PageNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DataClassification: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_FieldRefTestFieldValue_WithMessage_CollectedFields()
    // CLAIM: FieldRef.TestField with a value with an Internal ErrorInfo with a Message collects the generic text with the empty id, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 3, true);
        Observer.Expect('nothing: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('nothing: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('SystemId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('PageNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DataClassification: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_FieldRefTestFieldValue_NoMessage_CollectedFields()
    // CLAIM: FieldRef.TestField with a value with an Internal ErrorInfo without a Message collects the generic text with the empty id, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 3, false);
        Observer.Expect('nothing: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('nothing: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('SystemId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('PageNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('DataClassification: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_FieldError_WithMessage_CollectedFields()
    // CLAIM: FieldError with an Internal ErrorInfo with a Message collects the field text, hides nothing, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 4, true);
        Observer.Expect('nothing: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_FieldError_NoMessage_CollectedFields()
    // CLAIM: FieldError with an Internal ErrorInfo without a Message collects the field text, hides nothing, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 4, false);
        Observer.Expect('nothing: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_FieldRefFieldError_WithMessage_CollectedFields()
    // CLAIM: FieldRef.FieldError with an Internal ErrorInfo with a Message collects the field text, hides nothing, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 5, true);
        Observer.Expect('nothing: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_FieldRefFieldError_NoMessage_CollectedFields()
    // CLAIM: FieldRef.FieldError with an Internal ErrorInfo without a Message collects the field text, hides nothing, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Internal, 5, false);
        Observer.Expect('nothing: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_TestField_WithMessage_CollectedFields()
    // CLAIM: TestField with a Client ErrorInfo collects its Message, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 0, true);
        Observer.Expect('nothing: message', 'message');
        Observer.Expect('nothing: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'message');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'message');
        Observer.Expect('TableId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'message');
        Observer.Expect('FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'message');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'message');
        Observer.Expect('RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'message');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'message');
        Observer.Expect('SystemId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'message');
        Observer.Expect('PageNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'message');
        Observer.Expect('DataClassification: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_TestField_NoMessage_CollectedFields()
    // CLAIM: TestField with a Client ErrorInfo without a Message collects the field text as Message, leaves DetailedMessage as it is, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 0, false);
        Observer.Expect('nothing: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_TestFieldValue_WithMessage_CollectedFields()
    // CLAIM: TestField with a value with a Client ErrorInfo collects its Message, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 1, true);
        Observer.Expect('nothing: message', 'message');
        Observer.Expect('nothing: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'message');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'message');
        Observer.Expect('TableId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'message');
        Observer.Expect('FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'message');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'message');
        Observer.Expect('RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'message');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'message');
        Observer.Expect('SystemId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'message');
        Observer.Expect('PageNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'message');
        Observer.Expect('DataClassification: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_TestFieldValue_NoMessage_CollectedFields()
    // CLAIM: TestField with a value with a Client ErrorInfo without a Message collects the field text as Message, leaves DetailedMessage as it is, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 1, false);
        Observer.Expect('nothing: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_FieldRefTestField_WithMessage_CollectedFields()
    // CLAIM: FieldRef.TestField with a Client ErrorInfo collects its Message, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 2, true);
        Observer.Expect('nothing: message', 'message');
        Observer.Expect('nothing: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'message');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'message');
        Observer.Expect('TableId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'message');
        Observer.Expect('FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'message');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'message');
        Observer.Expect('RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'message');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'message');
        Observer.Expect('SystemId: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'message');
        Observer.Expect('PageNo: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'message');
        Observer.Expect('DataClassification: fields', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_FieldRefTestField_NoMessage_CollectedFields()
    // CLAIM: FieldRef.TestField with a Client ErrorInfo without a Message collects the field text as Message, leaves DetailedMessage as it is, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 2, false);
        Observer.Expect('nothing: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'Text Field must have a value in ALT Universal: Entry No.=1. It cannot be zero or empty.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_FieldRefTestFieldValue_WithMessage_CollectedFields()
    // CLAIM: FieldRef.TestField with a value with a Client ErrorInfo collects its Message, and fills DetailedMessage, TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 3, true);
        Observer.Expect('nothing: message', 'message');
        Observer.Expect('nothing: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'message');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'message');
        Observer.Expect('TableId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'message');
        Observer.Expect('FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'message');
        Observer.Expect('TableId and FieldNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'message');
        Observer.Expect('RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'message');
        Observer.Expect('TableId, FieldNo and RecordId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'message');
        Observer.Expect('SystemId: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'message');
        Observer.Expect('PageNo: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'message');
        Observer.Expect('DataClassification: fields', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''. | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_FieldRefTestFieldValue_NoMessage_CollectedFields()
    // CLAIM: FieldRef.TestField with a value with a Client ErrorInfo without a Message collects the field text as Message, leaves DetailedMessage as it is, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 3, false);
        Observer.Expect('nothing: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'Text Field must be equal to ''x''  in ALT Universal: Entry No.=1. Current value is ''''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_FieldError_WithMessage_CollectedFields()
    // CLAIM: FieldError with a Client ErrorInfo with a Message collects the field text, hides nothing, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 4, true);
        Observer.Expect('nothing: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_FieldError_NoMessage_CollectedFields()
    // CLAIM: FieldError with a Client ErrorInfo without a Message collects the field text, hides nothing, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 4, false);
        Observer.Expect('nothing: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_FieldRefFieldError_WithMessage_CollectedFields()
    // CLAIM: FieldRef.FieldError with a Client ErrorInfo with a Message collects the field text, hides nothing, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 5, true);
        Observer.Expect('nothing: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure ClientErrorInfo_FieldRefFieldError_NoMessage_CollectedFields()
    // CLAIM: FieldRef.FieldError with a Client ErrorInfo without a Message collects the field text, hides nothing, and fills TableId, FieldNo and RecordId where the ErrorInfo has none.
    begin
        Initialize();

        ObserveCollected(ErrorType::Client, 5, false);
        Observer.Expect('nothing: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('nothing: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DetailedMessage: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('DetailedMessage: fields', 'detail | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId: fields', ' | 18 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('FieldNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('FieldNo: fields', ' | 60000 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId and FieldNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId and FieldNo: fields', ' | 18 | 9 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('RecordId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('RecordId: fields', ' | 60000 | 6 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('TableId, FieldNo and RecordId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('TableId, FieldNo and RecordId: fields', ' | 18 | 9 | 0 | ALT Universal: 9 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('SystemId: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('SystemId: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {6F9619FF-8B86-D011-B42D-00C04FC964FF} | CustomerContent');
        Observer.Expect('PageNo: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('PageNo: fields', ' | 60000 | 6 | 22 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | CustomerContent');
        Observer.Expect('DataClassification: message', 'You must specify Text Field in ALT Universal Entry No.=''1''.');
        Observer.Expect('DataClassification: fields', ' | 60000 | 6 | 0 | ALT Universal: 1 | {00000000-0000-0000-0000-000000000000} | SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure EndOfScope_TwoErrorsInternalFirst_SummaryHasEmptyId()
    // CLAIM: a procedure that ends with two collected errors, the first Internal, raises the summary text with the generic text and the empty Guid in it, whatever the second one is.
    begin
        Initialize();

        asserterror LeaveTwo(Make(ErrorType::Internal, true, 0), Make(ErrorType::Internal, true, 0));
        ObserveLastError('two internal');
        asserterror LeaveTwo(Make(ErrorType::Internal, true, 0), Make(ErrorType::Client, true, 0));
        ObserveLastError('internal and client');
        asserterror LeaveTwo(Make(ErrorType::Client, true, 0), Make(ErrorType::Internal, true, 0));
        ObserveLastError('client and internal');
        Observer.Expect('two internal text', 'Multiple errors occurred during the operation the first of which is: An error has occurred. If the error persists, please contact your system administrator.\Correlation ID=00000000-0000-0000-0000-000000000000. All errors can be found under ''Detailed Information''.');
        Observer.Expect('two internal code', 'Dialog');
        Observer.Expect('two internal redacted', NotShownLbl);
        Observer.Expect('internal and client text', 'Multiple errors occurred during the operation the first of which is: An error has occurred. If the error persists, please contact your system administrator.\Correlation ID=00000000-0000-0000-0000-000000000000. All errors can be found under ''Detailed Information''.');
        Observer.Expect('internal and client code', 'Dialog');
        Observer.Expect('internal and client redacted', NotShownLbl);
        Observer.Expect('client and internal text', 'Multiple errors occurred during the operation the first of which is: message. All errors can be found under ''Detailed Information''.');
        Observer.Expect('client and internal code', 'Dialog');
        Observer.Expect('client and internal redacted', NotShownLbl);
        Observer.Verify();
    end;

    [Test]
    procedure EndOfScope_OneErrorOfFieldError_TextIsNotHidden()
    // CLAIM: a procedure that ends with one error that FieldError collected raises the field text, for an Internal ErrorInfo too.
    begin
        Initialize();

        asserterror LeaveOne(4, Make(ErrorType::Internal, true, 0));
        ObserveLastError('internal');
        asserterror LeaveOne(4, Make(ErrorType::Client, true, 0));
        ObserveLastError('client');
        Observer.Expect('internal text', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('internal code', 'Dialog');
        Observer.Expect('internal redacted', NotShownLbl);
        Observer.Expect('client text', 'Text Field message in ALT Universal Entry No.=''1''.');
        Observer.Expect('client code', 'Dialog');
        Observer.Expect('client redacted', NotShownLbl);
        Observer.Verify();
    end;

    [Test]
    procedure Raised_DataClassification_ReadsCustomerContent()
    // CLAIM: after Error raised an ErrorInfo, its DataClassification reads CustomerContent, Internal or Client, collectible or not; after TestField or FieldError raised one, it reads what was set.
    var
        EI: ErrorInfo;
        Type: ErrorType;
        Types: List of [Integer];
        Ordinal: Integer;
    begin
        Initialize();

        Types.Add(1);
        Types.Add(0);
        foreach Ordinal in Types do begin
            if Ordinal = 1 then
                Type := ErrorType::Internal
            else
                Type := ErrorType::Client;
            EI := Make(Type, true, 9);
            if TryError(EI) then;
            Observer.Observe(Format(Type) + ' Error, collectible', Format(EI.DataClassification));
            EI := Make(Type, true, 9);
            EI.Collectible(false);
            if TryError(EI) then;
            Observer.Observe(Format(Type) + ' Error', Format(EI.DataClassification));
            EI.DataClassification(DataClassification::AccountData);
            Observer.Observe(Format(Type) + ' Error, then set', Format(EI.DataClassification));
            EI := Make(Type, true, 9);
            if TryCall(0, EI) then;
            Observer.Observe(Format(Type) + ' TestField', Format(EI.DataClassification));
            EI := Make(Type, true, 9);
            if TryCall(4, EI) then;
            Observer.Observe(Format(Type) + ' FieldError', Format(EI.DataClassification));
        end;
        Observer.Expect('Internal Error, collectible', 'CustomerContent');
        Observer.Expect('Internal Error', 'CustomerContent');
        Observer.Expect('Internal Error, then set', 'AccountData');
        Observer.Expect('Internal TestField', 'SystemMetadata');
        Observer.Expect('Internal FieldError', 'SystemMetadata');
        Observer.Expect('Client Error, collectible', 'CustomerContent');
        Observer.Expect('Client Error', 'CustomerContent');
        Observer.Expect('Client Error, then set', 'AccountData');
        Observer.Expect('Client TestField', 'SystemMetadata');
        Observer.Expect('Client FieldError', 'SystemMetadata');
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_PageAction_CollectedEmptyId()
    // CLAIM: an Internal error collected in a page trigger has the empty Guid as its correlation id.
    var
        CollectPage: TestPage "ERR ErrorInfo Collect Page";
    begin
        Initialize();

        CollectPage.OpenView();
        CollectPage.CollectOne.Invoke();
        Observer.Observe('id', CopyStr(CollectPage.Shown.Value, StrPos(CollectPage.Shown.Value, CidLbl) + StrLen(CidLbl)));
        Observer.Expect('id', EmptyIdLbl);
        Observer.Verify();
    end;

    [Test]
    procedure InternalErrorInfo_PageBackgroundTask_NewIdRaisedEmptyIdCollected()
    // CLAIM: in a page background task too, a collected Internal error has the empty Guid as its correlation id and a raised one a new id; GetLastErrorText reads a line break there where a test reads a backslash, for a Client error too.
    var
        CollectPage: TestPage "ERR ErrorInfo Collect Page";
        Parameters: Dictionary of [Text, Text];
        Results: Dictionary of [Text, Text];
    begin
        Initialize();

        CollectPage.OpenView();
        Results := CollectPage.RunPageBackgroundTask(Codeunit::"ERR ErrorInfo Collect Worker", Parameters);
        Observer.Observe('collected', Shape(Results.Get('collected')));
        Observer.Observe('raised', Shape(Results.Get('raised')));
        Observer.Observe('end', Shape(Results.Get('end')));
        Observer.Observe('client', Results.Get('client'));
        Observer.Expect('collected', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('raised', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=new id of 36 characters');
        Observer.Expect('end', 'An error has occurred. If the error persists, please contact your system administrator.\r\nCorrelation ID=00000000-0000-0000-0000-000000000000');
        Observer.Expect('client', 'one\r\ntwo');
        Observer.Verify();
    end;

    local procedure SystemIdOf(T: Text): Text
    var
        EI: ErrorInfo;
    begin
        EI.SystemId(T);
        exit(Format(EI.SystemId));
    end;

    [Test]
    procedure ErrorInfo_SystemId_FromText_ReadsAsGuid()
    // CLAIM: SystemId takes a text with a Guid, a literal or a variable, upper or lower case, with braces, parentheses or neither, and without hyphens, then also with blanks around it.
    var
        EI: ErrorInfo;
    begin
        Initialize();

        EI.SystemId('{6F9619FF-8B86-D011-B42D-00C04FC964FF}');
        Observer.Observe('literal', Format(EI.SystemId = GuidLbl));
        EI.SystemId := '6F9619FF-8B86-D011-B42D-00C04FC964FF';
        Observer.Observe('assigned literal', Format(EI.SystemId = GuidLbl));
        Observer.Observe('variable', Format(SystemIdOf('{6F9619FF-8B86-D011-B42D-00C04FC964FF}') = GuidLbl));
        Observer.Observe('lower case', Format(SystemIdOf('{6f9619ff-8b86-d011-b42d-00c04fc964ff}') = GuidLbl));
        Observer.Observe('no braces', Format(SystemIdOf('6F9619FF-8B86-D011-B42D-00C04FC964FF') = GuidLbl));
        Observer.Observe('no hyphens', Format(SystemIdOf('6F9619FF8B86D011B42D00C04FC964FF') = GuidLbl));
        Observer.Observe('no hyphens, blanks around', Format(SystemIdOf(' 6F9619FF8B86D011B42D00C04FC964FF ') = GuidLbl));
        Observer.Observe('parentheses', Format(SystemIdOf('(6F9619FF-8B86-D011-B42D-00C04FC964FF)') = GuidLbl));
        Observer.Expect('literal', 'Yes');
        Observer.Expect('assigned literal', 'Yes');
        Observer.Expect('variable', 'Yes');
        Observer.Expect('lower case', 'Yes');
        Observer.Expect('no braces', 'Yes');
        Observer.Expect('no hyphens', 'Yes');
        Observer.Expect('no hyphens, blanks around', 'Yes');
        Observer.Expect('parentheses', 'Yes');
        Observer.Verify();
    end;

    [Test]
    procedure ErrorInfo_SystemId_FromNoGuid_Throws()
    // CLAIM: SystemId with a text that is no Guid, the empty one and a Guid in braces with blanks around it too, raises InvalidGuidFormat.
    begin
        Initialize();

        asserterror SystemIdOf('{x}');
        Observer.Observe('no guid', GetLastErrorCode());
        asserterror SystemIdOf('');
        Observer.Observe('empty', GetLastErrorCode());
        asserterror SystemIdOf(' {6F9619FF-8B86-D011-B42D-00C04FC964FF} ');
        Observer.Observe('braces, blanks around', GetLastErrorCode());
        Observer.Expect('no guid', 'InvalidGuidFormat');
        Observer.Expect('empty', 'InvalidGuidFormat');
        Observer.Expect('braces, blanks around', 'InvalidGuidFormat');
        Observer.Verify();
    end;

    local procedure ObserveCallstack(Name: Text; EI: ErrorInfo)
    var
        T: Text;
    begin
        T := EI.Callstack;
        Observer.Observe(Name, Format(EI.Callstack = '') + ' | ' + Format(EI.Callstack <> '') + ' | ' + Format(T = '') + ' | ' + Format(Empty(EI.Callstack)));
    end;

    [Test]
    procedure ErrorInfo_CallstackNotCollected_ComparedInlineAndInVariable()
    // CLAIM: the Callstack of an ErrorInfo that was not collected compares as not equal to '' where it is read in the comparison, and as equal to '' once it is in a variable or a parameter; that of a collected one is not empty in any way.
    var
        Fresh: ErrorInfo;
        Raised: ErrorInfo;
        Given: ErrorInfo;
    begin
        Initialize();

        ObserveCallstack('fresh', Fresh);
        ObserveCallstack('created', ErrorInfo.Create('message'));
        Raised := Make(ErrorType::Client, true, 0);
        if TryError(Raised) then;
        ObserveCallstack('raised', Raised);
        Given := Make(ErrorType::Client, true, 0);
        ObserveCallstack('collected', Collected(0, Given));
        ObserveCallstack('given', Given);
        Observer.Expect('fresh', 'No | Yes | Yes | Yes');
        Observer.Expect('created', 'No | Yes | Yes | Yes');
        Observer.Expect('raised', 'No | Yes | Yes | Yes');
        Observer.Expect('collected', 'No | Yes | No | No');
        Observer.Expect('given', 'No | Yes | Yes | Yes');
        Observer.Verify();
    end;
}
