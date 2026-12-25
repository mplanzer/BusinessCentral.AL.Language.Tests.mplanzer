// BC Documentation: https://learn.microsoft.com/en-us/dynamics365/business-central/dev-itpro/developer/methods-auto/navapp/navapp-getresourceasjson-method
// Scope: in-scope
// Fixtures used: none; the resources added here: session/res/jx (40 small files: j01 to j24 without j14, k01 to k17; the named files belong to the second probe below)
// local object: ids 93055 and 93056 are free in the whole tree (check-object-ids and the cross-PR check).
// Probe (al-runner PR 10804, follow-up of NavAppResourceListJson.al): is NavApp.GetResourceAsJson(Name[, Encoding]) the same as
//   JsonObject.ReadFrom(NavApp.GetResourceAsText(Name[, Encoding]))? Each cell reads one resource file both ways in a TryFunction and
//   compares the outcome (the written object, or the error code and text). 88 cells: 40 files without an encoding and with UTF8, and
//   UTF16, Windows and MSDos on some of them. The k files are the cells of the earlier draft PR 2271 (a blank or /* */ around a number or array,
//   and a mark with a blank or comment). A cell starts with `same:` when both routes end alike, `DIFFERENT` when they do not.
//   Facts (BC 27.5, 28.5 and 29.0 equal):
//   - Every failure of GetResourceAsJson is one error: InvalidJsonData "The data does not represent a valid JSON token." An object returns.
//   - ReadFrom of the same text gives that error too for: text that is not JSON (`abc`), a byte order mark in front (the text keeps it:
//     with an object, an array, text, or blanks only), a blank-only file, a UTF-16 file with a mark (FF FE) read with no encoding, UTF8
//     or UTF16, and a UTF-8 file (`{"x":1}`, with or without a mark) read as UTF16.
//   - ReadFrom gives another error, InvalidJsonType "JSON tokens of type '<T>' are not supported by this implementation.", when the text
//     is JSON but not an object: T is Array (`[1] x`, `[1,2]`, also with Windows and MSDos), Integer (`1 x`), String, Boolean, Null,
//     and Comment (`// c` and a new line before the object). GetResourceAsJson gives InvalidJsonData for all of these. The two calls are
//     NOT the same for these cells.
//   - Both calls return the same object for: text behind the object (`{"x":1} 2`, `{"x":1} // c`, `{"x":1}` and a block comment on the
//     next line), a repeated key (the last value wins: {"a":3,"b":2}), a trailing comma, single quotes, and a UTF-16 file read as UTF8
//     (the NUL characters stay in the names: {"\u0000x\u0000":1}), and the same UTF-16 file without a mark read as UTF16 ({"x":1}).
//   - Blanks and /* */ comments change no result: `42`, `42` + new line, `42 ` and `42 /* c */` give InvalidJsonType Integer from ReadFrom,
//     `/* c */ 42` and `/* c */ {"x":1}` give InvalidJsonType Comment, `[1,/* c */2]`, `[1,2] /* c */`, `[1,2]` and `[1,2]` + new line give Array;
//     GetResourceAsJson raises InvalidJsonData for all. `{"x":1} /* c */` is an object in both. A mark in front of an object, with a new line,
//     blanks, a comment after, inside or before the value, gives InvalidJsonData in both.
//   - An empty file cannot be packaged ("Resources cannot be zero-byte files", AL0866), so no cell holds one.
//   Measured with a standalone app on local BC 27.5, 28.5 and 29.0 (Linux, W1, en-US session) on 2026-12-15.
//   Second probe (al-runner issue 9817, PR 11811): the shapes the 88 cells do not hold. The tests are named after the area, the files after the shape:
//   r- a repeated key, w- white space, z- a zero byte, o- an object outside strict JSON, c- characters outside ASCII, q- a key without quotes,
//   n- no object, b- an object that does not read, u- UTF-16. `Cell` is GetResourceAsJson and JsonObject.ReadFrom(GetResourceAsText);
//   `ObjectCell` adds JsonToken.ReadFrom(Text) and JsonObject and JsonToken.ReadFrom(InStream); `ArrayCell` and `ValueCell` read a JsonArray or JsonValue.
//   All these calls read a text alike. Facts:
//   - A repeated key keeps its first place and takes the last value: for any number and kind of members between, any place, any kind of value
//     (an object is replaced, not merged), several repeated keys, three times the same key, and at any depth. Keys are compared by their text.
//   - Every white space character (codes 9 to 13 and 32, U+0085, U+00A0, U+1680, U+2000 to U+200A, U+2028, U+2029, U+202F, U+205F, U+3000) is a blank
//     before, between and behind the tokens. U+200B, U+180E and the codes 27 and 31 are not.
//   - ReadFrom(Text) and GetResourceAsJson skip a zero byte before, between and behind the tokens; in a key or a text it stays; in a number or a word the
//     text is not JSON. So a UTF-16 file without a mark that is read as UTF-8 is an array, a number, a text or an object.
//   - Without an encoding GetResourceAsJson reads one character per byte (Windows-1252), as GetResourceAsText does: the UTF-8 form of U+00E9 gives two characters.
//   - A key without quotes holds letters and digits of any script, `_` and `$`, also in the first place.
//   - A `//` comment reads after a brace, a member, a comma and a colon, also when a carriage return ends it, but not between a key and its colon.
//   - Not JSON: 01.5 and 01e2 as a member value. An array may have empty elements (`undefined`).
//   Measured with a standalone app on local BC 28.5 (Linux, W1, en-US session) on 2026-12-25; 27.5 and 29.0 by the CI of the pull request.
//   Not measured: these files with UTF16, Windows and MSDos (one file with UTF16 only), a zero byte through an InStream (json/json/JsonReadFromZeroBytes.al).
// BC versions: 27, 28, 29 by CI
codeunit 93055 "Resource Json Equivalence"
{
    procedure Reading(Name: Text; Enc: Integer): Text
    var
        TextRoute: Text;
        JsonRoute: Text;
    begin
        TextRoute := ViaText(Name, Enc);
        JsonRoute := ViaJson(Name, Enc);
        if TextRoute = JsonRoute then
            exit('same: ' + TextRoute);
        exit('DIFFERENT text: ' + TextRoute + ' json: ' + JsonRoute);
    end;

    local procedure ViaText(Name: Text; Enc: Integer): Text
    var
        J: JsonObject;
        R: Text;
    begin
        if TryText(Name, Enc, J) then begin
            J.WriteTo(R);
            exit('ok ' + R);
        end;
        R := 'E ' + GetLastErrorCode() + ' ' + GetLastErrorText();
        ClearLastError();
        exit(R);
    end;

    local procedure ViaJson(Name: Text; Enc: Integer): Text
    var
        J: JsonObject;
        R: Text;
    begin
        if TryJson(Name, Enc, J) then begin
            J.WriteTo(R);
            exit('ok ' + R);
        end;
        R := 'E ' + GetLastErrorCode() + ' ' + GetLastErrorText();
        ClearLastError();
        exit(R);
    end;

    [TryFunction]
    local procedure TryText(Name: Text; Enc: Integer; var J: JsonObject)
    var
        Txt: Text;
    begin
        case Enc of
            0:
                Txt := NavApp.GetResourceAsText(Name);
            1:
                Txt := NavApp.GetResourceAsText(Name, TextEncoding::UTF8);
            2:
                Txt := NavApp.GetResourceAsText(Name, TextEncoding::UTF16);
            3:
                Txt := NavApp.GetResourceAsText(Name, TextEncoding::Windows);
            4:
                Txt := NavApp.GetResourceAsText(Name, TextEncoding::MSDos);
        end;
        J.ReadFrom(Txt);
    end;

    [TryFunction]
    local procedure TryJson(Name: Text; Enc: Integer; var J: JsonObject)
    begin
        case Enc of
            0:
                J := NavApp.GetResourceAsJson(Name);
            1:
                J := NavApp.GetResourceAsJson(Name, TextEncoding::UTF8);
            2:
                J := NavApp.GetResourceAsJson(Name, TextEncoding::UTF16);
            3:
                J := NavApp.GetResourceAsJson(Name, TextEncoding::Windows);
            4:
                J := NavApp.GetResourceAsJson(Name, TextEncoding::MSDos);
        end;
    end;
}

codeunit 93056 "Resource Json Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Written: Text; // what the last successful read of ObjectCell or ArrayCell wrote back

    local procedure Cell(Name: Text; Enc: Integer; Expected: Text)
    var
        Equiv: Codeunit "Resource Json Equivalence";
        Actual: Text;
    begin
        Actual := Equiv.Reading('jx/' + Name + '.json', Enc);
        if Actual <> Expected then
            Error('%1/%2 => %3', Name, Enc, Actual);
    end;

    [Test]
    procedure Equivalence_01()
    begin
        Cell('j01', 0, 'same: ok {"x":1}');
        Cell('j02', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j03', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j04', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Comment'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j05', 0, 'same: ok {"x":1}');
        Cell('j06', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_02()
    begin
        Cell('j07', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j08', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j09', 0, 'same: ok {"a":3,"b":2}');
        Cell('j10', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j11', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''String'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j12', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Boolean'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_03()
    begin
        Cell('j13', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Null'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j15', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j16', 0, 'same: ok {"x":1}');
        Cell('j17', 0, 'same: ok {"x":1}');
        Cell('j18', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j19', 0, 'same: ok {"\u0000x\u0000":1}');
    end;

    [Test]
    procedure Equivalence_04()
    begin
        Cell('j20', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j21', 0, 'same: ok {"x":1}');
        Cell('j22', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j23', 0, 'same: ok {"x":1}');
        Cell('j24', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j01', 1, 'same: ok {"x":1}');
    end;

    [Test]
    procedure Equivalence_05()
    begin
        Cell('j02', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j03', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j04', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Comment'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j05', 1, 'same: ok {"x":1}');
        Cell('j06', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j07', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_06()
    begin
        Cell('j08', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j09', 1, 'same: ok {"a":3,"b":2}');
        Cell('j10', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j11', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''String'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j12', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Boolean'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j13', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Null'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_07()
    begin
        Cell('j15', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j16', 1, 'same: ok {"x":1}');
        Cell('j17', 1, 'same: ok {"x":1}');
        Cell('j18', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j19', 1, 'same: ok {"\u0000x\u0000":1}');
        Cell('j20', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_08()
    begin
        Cell('j21', 1, 'same: ok {"x":1}');
        Cell('j22', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j23', 1, 'same: ok {"x":1}');
        Cell('j24', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j18', 2, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j19', 2, 'same: ok {"x":1}');
    end;

    [Test]
    procedure Equivalence_09()
    begin
        Cell('j20', 3, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j20', 4, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j21', 3, 'same: ok {"x":1}');
        Cell('j21', 4, 'same: ok {"x":1}');
        Cell('j21', 2, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('j22', 2, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_10()
    begin
        Cell('k01', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k01', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k02', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k02', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k03', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k03', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_11()
    begin
        Cell('k04', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k04', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k05', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Comment'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k05', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Comment'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k06', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k06', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_12()
    begin
        Cell('k07', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k07', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k08', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k08', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k09', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k09', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_13()
    begin
        Cell('k10', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k10', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k11', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k11', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k12', 0, 'same: ok {"x":1}');
        Cell('k12', 1, 'same: ok {"x":1}');
    end;

    [Test]
    procedure Equivalence_14()
    begin
        Cell('k13', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Comment'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k13', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Comment'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k14', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k14', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k15', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k15', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure Equivalence_15()
    begin
        Cell('k16', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k16', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k17', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('k17', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_MembersBetween()
    // CLAIM: a repeated key keeps its first place and takes the last value, whatever stands between: 2 and 10 members, a text, an object, an array, or true, null and a decimal.
    begin
        ObjectCell('r-2-between', 0, 'same: ok {"a":4,"b":2,"c":3}');
        ObjectCell('r-10-between', 0, 'same: ok {"a":11,"b":1,"c":2,"d":3,"e":4,"f":5,"g":6,"h":7,"i":8,"j":9,"k":10}');
        ObjectCell('r-text-between', 0, 'same: ok {"a":3,"b":"x"}');
        ObjectCell('r-object-between', 0, 'same: ok {"a":3,"b":{"d":1}}');
        ObjectCell('r-array-between', 0, 'same: ok {"a":3,"b":[1,2]}');
        ObjectCell('r-mixed-between', 0, 'same: ok {"a":3,"b":true,"c":null,"d":1.5}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_Position()
    // CLAIM: the same when the repeated key is a middle or the last-but-one member, next to its first place, or followed by members.
    begin
        ObjectCell('r-middle', 0, 'same: ok {"x":0,"a":3,"b":2,"y":4}');
        ObjectCell('r-last-but-one', 0, 'same: ok {"x":0,"a":3,"b":2}');
        ObjectCell('r-adjacent-second', 0, 'same: ok {"x":0,"a":2}');
        ObjectCell('r-adjacent-then-more', 0, 'same: ok {"a":2,"b":3}');
        ObjectCell('r-then-more', 0, 'same: ok {"a":3,"b":2,"c":4}');
        ObjectCell('r-trailing-comma', 0, 'same: ok {"a":3,"b":2}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_ValuesOfOneKind()
    // CLAIM: the same for every kind of value; an object or array is replaced, not merged.
    begin
        ObjectCell('r-decimal', 0, 'same: ok {"a":2.25,"b":2}');
        ObjectCell('r-text', 0, 'same: ok {"a":"y","b":2}');
        ObjectCell('r-boolean', 0, 'same: ok {"a":false,"b":2}');
        ObjectCell('r-null', 0, 'same: ok {"a":null,"b":2}');
        ObjectCell('r-object', 0, 'same: ok {"a":{"y":2},"b":2}');
        ObjectCell('r-array', 0, 'same: ok {"a":[3],"b":2}');
        ObjectCell('r-object-adjacent', 0, 'same: ok {"a":{"y":2}}');
        ObjectCell('r-array-adjacent', 0, 'same: ok {"a":[3]}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_ChangeOfKind()
    // CLAIM: the same when the later value is of another kind.
    begin
        ObjectCell('r-number-text', 0, 'same: ok {"a":"x","b":2}');
        ObjectCell('r-text-decimal', 0, 'same: ok {"a":1.5,"b":2}');
        ObjectCell('r-number-object', 0, 'same: ok {"a":{"x":1},"b":2}');
        ObjectCell('r-object-number', 0, 'same: ok {"a":1,"b":2}');
        ObjectCell('r-array-null', 0, 'same: ok {"a":null,"b":2}');
        ObjectCell('r-null-array', 0, 'same: ok {"a":[1],"b":2}');
        ObjectCell('r-object-array', 0, 'same: ok {"a":[1],"b":2}');
        ObjectCell('r-boolean-number', 0, 'same: ok {"a":0,"b":2}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_TwoKeys()
    // CLAIM: the same for two different repeated keys, one after the other, nested and crossed.
    begin
        ObjectCell('r-two-in-turn', 0, 'same: ok {"a":2,"b":4}');
        ObjectCell('r-two-crossed', 0, 'same: ok {"a":3,"b":4}');
        ObjectCell('r-two-nested', 0, 'same: ok {"a":4,"b":3}');
        ObjectCell('r-two-apart', 0, 'same: ok {"a":4,"b":3,"c":5}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_ThreeTimes()
    // CLAIM: the same for a key that stands three times, with members between or next to each other.
    begin
        ObjectCell('r-three-apart', 0, 'same: ok {"a":5,"b":2,"c":4}');
        ObjectCell('r-three-adjacent', 0, 'same: ok {"a":3}');
        ObjectCell('r-three-adjacent-first', 0, 'same: ok {"a":4,"b":3}');
        ObjectCell('r-three-adjacent-last', 0, 'same: ok {"a":4,"b":2}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_NestedObject()
    // CLAIM: the same in an object below the root, as a member, in an array, two levels down, and in both the root and the nested object.
    begin
        ObjectCell('r-nested', 0, 'same: ok {"n":{"a":3,"b":2}}');
        ObjectCell('r-nested-adjacent', 0, 'same: ok {"n":{"a":2}}');
        ObjectCell('r-nested-middle', 0, 'same: ok {"n":{"x":0,"a":[1],"b":"t","y":4}}');
        ObjectCell('r-nested-two-three', 0, 'same: ok {"n":{"a":5,"b":4}}');
        ObjectCell('r-nested-in-array', 0, 'same: ok {"n":[{"a":3,"b":2}]}');
        ObjectCell('r-nested-deeper', 0, 'same: ok {"m":{"n":{"a":3,"b":2}}}');
        ObjectCell('r-nested-and-root', 0, 'same: ok {"a":{"b":3,"a":2},"b":2}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_KeyWritten()
    // CLAIM: whether two keys are the same is decided by the text of the key: quotes, no quotes and an escape do not matter, the case does.
    begin
        ObjectCell('r-case', 0, 'same: ok {"a":1,"b":2,"A":3}');
        ObjectCell('r-single-quoted', 0, 'same: ok {"a":3,"b":2}');
        ObjectCell('r-unquoted', 0, 'same: ok {"a":3,"b":2}');
        ObjectCell('r-escaped', 0, 'same: ok {"a":3,"b":2}');
        ObjectCell('r-empty-key', 0, 'same: ok {"":3,"b":2}');
        ObjectCell('r-blank-in-key', 0, 'same: ok {"a":1,"b":2,"a ":3}');
        ObjectCell('r-non-ascii-key', 1, 'same: ok {"é":3,"b":2}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_Broken()
    // CLAIM: a text that breaks at or after the repeated key is not JSON.
    begin
        ObjectCell('r-no-value', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('r-no-colon', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('r-not-closed', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_InArray()
    // CLAIM: the same for an object that is an element of the root array.
    begin
        ArrayCell('r-array-root', 'same: ok [{"a":3,"b":2}]');
        ArrayCell('r-array-root-adjacent', 'same: ok [{"a":2}]');
        ArrayCell('r-array-root-three', 'same: ok [{"x":0,"a":null,"b":"t","c":2}]');
        ArrayCell('r-array-root-deeper', 'same: ok [[{"a":3,"b":2}],{"n":{"a":3,"b":2}}]');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_OtherKind()
    // CLAIM: a text with a repeated key that is JSON of another kind than the variable gives the error of the kind: an array for a JsonObject.
    begin
        Cell('r-array-root', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_ObjectIntoArray()
    // CLAIM: the same: an object for a JsonArray.
    begin
        ArrayCell('r-2-between', 'same: E InvalidJsonType JSON tokens of type ''Object'' are not supported by this implementation. token: ok {"a":4,"b":2,"c":3} token stream: ok {"a":4,"b":2,"c":3}');
    end;

    [Test]
    procedure GetResourceAsJson_RepeatedKey_IntoValue()
    // CLAIM: the same: an object and an array for a JsonValue.
    begin
        ValueCell('r-2-between', 'same: E InvalidJsonType JSON tokens of type ''Object'' are not supported by this implementation.');
        ValueCell('r-array-root', 'same: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation.');
    end;

    [Test]
    procedure GetResourceAsJson_WhiteSpace_BeforeObject()
    // CLAIM: every white space character before the object is a blank; a zero-width space and an escape character are not.
    begin
        ObjectCell('w-vertical-tab', 0, 'same: ok {"x":1}');
        ObjectCell('w-form-feed', 0, 'same: ok {"x":1}');
        ObjectCell('w-mixed', 0, 'same: ok {"x":1}');
        ObjectCell('w-next-line', 1, 'same: ok {"x":1}');
        ObjectCell('w-no-break-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-ogham-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-em-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-line-separator', 1, 'same: ok {"x":1}');
        ObjectCell('w-paragraph-separator', 1, 'same: ok {"x":1}');
        ObjectCell('w-narrow-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-math-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-ideographic-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-every-one', 1, 'same: ok {"x":1,"y":[2,"z"]}');
        ObjectCell('w-zero-width-space', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('w-mongolian-separator', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('w-escape-character', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('w-unit-separator', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_WhiteSpace_NoObjectBehind()
    // CLAIM: white space before an array, before text that is no JSON, and alone.
    begin
        Cell('w-vertical-tab-array', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('w-form-feed-array', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('w-no-break-space-array', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('w-vertical-tab-text', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('w-form-feed-text', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('w-vertical-tab-only', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('w-form-feed-only', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('w-no-break-space-only', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_WhiteSpace_InsideObject()
    // CLAIM: the same characters between the tokens of an object.
    begin
        ObjectCell('w-in-open-form-feed', 0, 'same: ok {"x":1}');
        ObjectCell('w-in-open-vertical-tab', 0, 'same: ok {"x":1}');
        ObjectCell('w-in-open-no-break-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-in-empty', 1, 'same: ok {}');
        ObjectCell('w-in-key-form-feed', 0, 'same: ok {"x":1}');
        ObjectCell('w-in-key-no-break-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-in-colon-form-feed', 0, 'same: ok {"x":1}');
        ObjectCell('w-in-colon-vertical-tab', 0, 'same: ok {"x":1}');
        ObjectCell('w-in-colon-no-break-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-in-number-form-feed', 0, 'same: ok {"x":1}');
        ObjectCell('w-in-number-vertical-tab', 0, 'same: ok {"x":1}');
        ObjectCell('w-in-number-no-break-space', 1, 'same: ok {"x":1}');
        ObjectCell('w-in-string-no-break-space', 1, 'same: ok {"x":"a"}');
        ObjectCell('w-in-word-vertical-tab', 0, 'same: ok {"x":true}');
        ObjectCell('w-in-word-no-break-space', 1, 'same: ok {"x":null}');
        ObjectCell('w-in-comma-form-feed', 0, 'same: ok {"x":1,"y":2}');
        ObjectCell('w-in-comma-no-break-space', 1, 'same: ok {"x":1,"y":2}');
    end;

    [Test]
    procedure GetResourceAsJson_WhiteSpace_InsideArray()
    // CLAIM: the same characters between the elements of an array, and behind the text.
    begin
        ObjectCell('w-in-array-open', 0, 'same: ok {"x":[1]}');
        ObjectCell('w-in-array-empty', 0, 'same: ok {"x":[]}');
        ObjectCell('w-in-array-comma', 0, 'same: ok {"x":[1,2]}');
        ObjectCell('w-in-array-end', 0, 'same: ok {"x":[1,2]}');
        ObjectCell('w-in-array-no-break-space', 1, 'same: ok {"x":[1,2]}');
        ObjectCell('w-in-comment', 0, 'same: ok {"x":1}');
        ObjectCell('w-behind-form-feed', 0, 'same: ok {"x":1}');
        ObjectCell('w-behind-no-break-space', 1, 'same: ok {"x":1}');
    end;

    [Test]
    procedure GetResourceAsJson_WhiteSpace_RootArray()
    // CLAIM: the same characters for a text that is an array.
    begin
        ArrayCell('w-root-array-vertical-tab', 'same: ok [1,2]');
        ArrayCell('w-root-array-form-feed', 'same: ok ["a",true]');
    end;

    [Test]
    procedure GetResourceAsJson_ZeroByte_OutsideObject()
    // CLAIM: a zero byte before, behind and in place of a text.
    begin
        Cell('z-before-object', 0, 'same: ok {"x":1}');
        Cell('z-behind-object', 0, 'same: ok {"x":1}');
        Cell('z-behind-object-text', 0, 'same: ok {"x":1}');
        Cell('z-before-array', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-behind-array', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-behind-number', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-behind-text', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-in-text', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-only', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-blank-before-object', 0, 'same: ok {"x":1}');
    end;

    [Test]
    procedure GetResourceAsJson_ZeroByte_Utf16WithoutMark()
    // CLAIM: a UTF-16 file without a mark, read as UTF-8: both byte orders, an object, an array, a number and a text.
    begin
        Cell('z-utf16-array', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-utf16-number', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Integer'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-utf16-text', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''String'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-utf16be-object', 0, 'same: ok {"\u0000x\u0000":1}');
        Cell('z-utf16be-array', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_ZeroByte_InsideObject()
    // CLAIM: a zero byte between the tokens of an object, in a number, a word, a key and a text.
    begin
        Cell('z-in-open', 0, 'same: ok {"x":1}');
        Cell('z-in-key-end', 0, 'same: ok {"x":1}');
        Cell('z-in-colon', 0, 'same: ok {"x":1}');
        Cell('z-in-value-end', 0, 'same: ok {"x":1}');
        Cell('z-in-comma', 0, 'same: ok {"x":1,"y":2}');
        Cell('z-in-number', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-in-word', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('z-in-key', 0, 'same: ok {"x\u0000y":1}');
        Cell('z-in-string', 0, 'same: ok {"x":"a\u0000b"}');
        Cell('z-in-unclosed', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_Object_ArrayElements()
    // CLAIM: empty elements of an array in the object.
    begin
        Cell('o-leading-comma', 0, 'same: ok {"a":[undefined,1]}');
        Cell('o-double-comma', 0, 'same: ok {"a":[1,undefined,2]}');
        Cell('o-comma-only', 0, 'same: ok {"a":[undefined]}');
        Cell('o-trailing-comma', 0, 'same: ok {"a":[1]}');
    end;

    [Test]
    procedure GetResourceAsJson_Object_Numbers()
    // CLAIM: numbers and words outside strict JSON as member values.
    begin
        Cell('o-infinity', 0, 'same: ok {"a":"Infinity"}');
        Cell('o-minus-infinity', 0, 'same: ok {"a":"-Infinity"}');
        Cell('o-nan', 0, 'same: ok {"a":"NaN"}');
        Cell('o-leading-zero', 0, 'same: ok {"a":1}');
        Cell('o-leading-zero-fraction', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('o-leading-zero-exponent', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('o-minus-leading-zero-fraction', 0, 'same: ok {"a":-1.5}');
        Cell('o-leading-point', 0, 'same: ok {"a":0.5}');
        Cell('o-trailing-point', 0, 'same: ok {"a":5.0}');
        Cell('o-hexadecimal', 0, 'same: ok {"a":16}');
        Cell('o-beyond-double', 0, 'same: ok {"a":"Infinity"}');
        Cell('o-undefined', 0, 'same: ok {"a":undefined}');
    end;

    [Test]
    procedure GetResourceAsJson_Object_ControlCharactersInText()
    // CLAIM: raw control characters in a text, a key and a single-quoted text of the object.
    begin
        Cell('o-raw-tab', 0, 'same: ok {"a":"x\ty"}');
        Cell('o-raw-line-feed', 0, 'same: ok {"a":"x\ny"}');
        Cell('o-raw-return', 0, 'same: ok {"a":"x\ry"}');
        Cell('o-raw-1', 0, 'same: ok {"a":"x\u0001y"}');
        Cell('o-raw-11', 0, 'same: ok {"a":"x\u000by"}');
        Cell('o-raw-31', 0, 'same: ok {"a":"x\u001fy"}');
        Cell('o-raw-tab-key', 0, 'same: ok {"a\tb":1}');
        Cell('o-raw-11-key', 0, 'same: ok {"a\u000bb":1}');
        Cell('o-raw-tab-single', 0, 'same: ok {"a":"x\ty"}');
        Cell('o-raw-tab-nested', 0, 'same: ok {"a":{"b":["x\ty"]}}');
    end;

    [Test]
    procedure GetResourceAsJson_Object_Comments()
    // CLAIM: a line comment in the object: after the brace, a member, a comma and a colon, and one that a carriage return ends.
    begin
        Cell('o-comment-open', 0, 'same: ok {"a":1}');
        Cell('o-comment-member', 0, 'same: ok {"a":1}');
        Cell('o-comment-comma', 0, 'same: ok {"a":1,"b":2}');
        Cell('o-comment-colon', 0, 'same: ok {"a":1}');
        Cell('o-comment-key', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('o-comment-return', 0, 'same: ok {"a":1}');
        Cell('o-comment-two', 0, 'same: ok {"a":1}');
        Cell('o-comment-open-end', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('o-comment-in-array', 0, 'same: ok {"a":[1,2]}');
        Cell('o-comment-block-not-closed', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_Encoding_OutsideAscii()
    // CLAIM: without an encoding the resource reads one character per byte (Windows-1252), with UTF8 as UTF-8.
    begin
        Cell('c-value', 0, 'same: ok {"x":"Ã©"}');
        Cell('c-value', 1, 'same: ok {"x":"é"}');
        Cell('c-key', 0, 'same: ok {"Ã©":1}');
        Cell('c-key', 1, 'same: ok {"é":1}');
        Cell('c-euro-surrogates', 0, 'same: ok {"x":"â‚¬ðŸ˜€"}');
        Cell('c-euro-surrogates', 1, 'same: ok {"x":"€😀"}');
        Cell('c-bytes-128-up', 0, 'same: ok {"x":"€Ÿ éÿ"}');
        Cell('c-byte-a0-before', 0, 'same: ok {"x":1}');
        Cell('c-byte-85-before', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_UnquotedKey()
    // CLAIM: which characters a key without quotes may hold.
    begin
        ObjectCell('q-digit-first', 0, 'same: ok {"1a":1}');
        ObjectCell('q-dollar', 0, 'same: ok {"$a$":1}');
        ObjectCell('q-underscore-digit', 0, 'same: ok {"_a1":1}');
        ObjectCell('q-minus', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('q-dot', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('q-blank', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('q-blank-behind', 0, 'same: ok {"a":1}');
        ObjectCell('q-letter', 1, 'same: ok {"é":1}');
        ObjectCell('q-letter-later', 1, 'same: ok {"aé":1}');
        ObjectCell('q-han', 1, 'same: ok {"中":1}');
        ObjectCell('q-other-digit', 1, 'same: ok {"a１":1}');
        ObjectCell('q-superscript', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('q-combining', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        ObjectCell('q-smart-quotes', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_NoObject_OtherTexts()
    // CLAIM: a decimal, an empty array, an empty object and texts with characters outside ASCII.
    begin
        Cell('n-decimal', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Float'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('n-empty-array', 0, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('n-empty-object', 0, 'same: ok {}');
        Cell('n-non-ascii-text', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('n-non-ascii-string', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''String'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('n-non-ascii-array', 1, 'DIFFERENT text: E InvalidJsonType JSON tokens of type ''Array'' are not supported by this implementation. json: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('n-non-ascii-number', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_BrokenObject_NonAscii()
    // CLAIM: a text that starts an object, does not read and holds characters outside ASCII.
    begin
        Cell('b-value', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('b-unclosed', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('b-unclosed-string', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('b-missing-colon', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('b-digit', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('b-replacement-character', 1, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
        Cell('b-ascii-value', 0, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    [Test]
    procedure GetResourceAsJson_Utf16_EvenNumberOfBytes()
    // CLAIM: an even number of ASCII bytes read as UTF-16 is not JSON.
    begin
        Cell('u-even-bytes', 2, 'same: E InvalidJsonData The data does not represent a valid JSON token.');
    end;

    // Every reader of one text that starts an object: JsonObject and JsonToken, from the Text and from an InStream of the same file, and GetResourceAsJson.
    local procedure ObjectCell(Name: Text; Enc: Integer; Expected: Text)
    var
        Equiv: Codeunit "Resource Json Equivalence";
        First: Text;
        Actual: Text;
    begin
        First := Equiv.Reading('jx/' + Name + '.json', Enc);
        Actual := First;
        AddRoute(Actual, First, 'token', Outcome(TryToken(Name, Enc, false)));
        AddRoute(Actual, First, 'object stream', Outcome(TryObjectStream(Name)));
        AddRoute(Actual, First, 'token stream', Outcome(TryToken(Name, 1, true)));
        if Actual <> Expected then
            Error('%1 => %2', Name, Actual);
    end;

    // The same for a text that starts an array: JsonArray and JsonToken, from the Text and from an InStream of the same file.
    local procedure ArrayCell(Name: Text; Expected: Text)
    var
        First: Text;
        Actual: Text;
    begin
        First := 'same: ' + Outcome(TryArray(Name, false));
        Actual := First;
        AddRoute(Actual, First, 'token', Outcome(TryToken(Name, 0, false)));
        AddRoute(Actual, First, 'array stream', Outcome(TryArray(Name, true)));
        AddRoute(Actual, First, 'token stream', Outcome(TryToken(Name, 1, true)));
        if Actual <> Expected then
            Error('%1 => %2', Name, Actual);
    end;

    // The same for a JsonValue.
    local procedure ValueCell(Name: Text; Expected: Text)
    var
        First: Text;
        Actual: Text;
    begin
        First := 'same: ' + Outcome(TryValue(Name, false));
        Actual := First;
        AddRoute(Actual, First, 'value stream', Outcome(TryValue(Name, true)));
        if Actual <> Expected then
            Error('%1 => %2', Name, Actual);
    end;

    local procedure AddRoute(var Actual: Text; First: Text; Route: Text; Result: Text)
    begin
        if 'same: ' + Result <> First then
            Actual += ' ' + Route + ': ' + Result;
    end;

    local procedure Outcome(Read: Boolean): Text
    var
        Result: Text;
    begin
        if Read then
            exit('ok ' + Written);
        Result := 'E ' + GetLastErrorCode() + ' ' + GetLastErrorText();
        ClearLastError();
        exit(Result);
    end;

    [TryFunction]
    local procedure TryObjectStream(Name: Text)
    var
        Stream: InStream;
        Object: JsonObject;
    begin
        NavApp.GetResource('jx/' + Name + '.json', Stream, TextEncoding::UTF8);
        Object.ReadFrom(Stream);
        Object.WriteTo(Written);
    end;

    [TryFunction]
    local procedure TryToken(Name: Text; Enc: Integer; FromStream: Boolean)
    var
        Stream: InStream;
        Token: JsonToken;
    begin
        if FromStream then begin
            NavApp.GetResource('jx/' + Name + '.json', Stream, TextEncoding::UTF8);
            Token.ReadFrom(Stream);
        end else
            if Enc = 1 then
                Token.ReadFrom(NavApp.GetResourceAsText('jx/' + Name + '.json', TextEncoding::UTF8))
            else
                Token.ReadFrom(NavApp.GetResourceAsText('jx/' + Name + '.json'));
        Token.WriteTo(Written);
    end;

    [TryFunction]
    local procedure TryArray(Name: Text; FromStream: Boolean)
    var
        Stream: InStream;
        Items: JsonArray;
    begin
        if FromStream then begin
            NavApp.GetResource('jx/' + Name + '.json', Stream, TextEncoding::UTF8);
            Items.ReadFrom(Stream);
        end else
            Items.ReadFrom(NavApp.GetResourceAsText('jx/' + Name + '.json'));
        Items.WriteTo(Written);
    end;

    [TryFunction]
    local procedure TryValue(Name: Text; FromStream: Boolean)
    var
        Stream: InStream;
        Item: JsonValue;
    begin
        if FromStream then begin
            NavApp.GetResource('jx/' + Name + '.json', Stream, TextEncoding::UTF8);
            Item.ReadFrom(Stream);
        end else
            Item.ReadFrom(NavApp.GetResourceAsText('jx/' + Name + '.json'));
        Item.WriteTo(Written);
    end;
}
