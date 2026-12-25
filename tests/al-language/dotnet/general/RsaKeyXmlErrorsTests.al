// BC Documentation: https://learn.microsoft.com/en-us/dynamics365/business-central/application/system-application/codeunit/system.security.encryption.rsa
// Scope: in-scope
// Fixtures used: Probe Observer (codeunit 69160); System Application codeunits "Cryptography Management", "Signature Key", RSA and RSACryptoServiceProvider
// Probe (al-runner issue 11501): the AL error text and code when the key XML given to the RSA functions of the System Application is broken.
//   The System Application passes the key to FromXmlString outside a TryFunction, so the .NET error reaches AL. Valid keys are made at run time.
//   Test name: <call>_<key>_<outcome>.
//   Call CmSignPss: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream).
//   Call CmSign: Cryptography Management.SignData(Text, key, SHA256, OutStream).
//   Call CmVerify: "Signature Key".FromXmlString(key), then Cryptography Management.VerifyData(Text, "Signature Key", SHA256, InStream).
//   Call RsaSign: RSA.SignData.
//   Call RsaVerify: RSA.VerifyData.
//   Call RsaEncrypt: RSA.Encrypt.
//   Call RsaDecrypt: RSA.Decrypt.
//   Call CspSign: RSACryptoServiceProvider.SignData.
//   Call CspVerify: RSACryptoServiceProvider.VerifyData.
//   Call CspEncrypt: RSACryptoServiceProvider.Encrypt.
//   Call CspDecrypt: RSACryptoServiceProvider.Decrypt.
//   Key Empty: an empty text.
//   Key Blank: one space.
//   Key PlainText: text that is not XML.
//   Key NotClosed: XML without the end tag.
//   Key OtherRoot: the elements of a valid public key in another root element.
//   Key RootOnly: the root element without content.
//   Key UnknownChild: the root element with an unknown element only.
//   Key NoModulus: a public key without Modulus.
//   Key ModulusNotBase64: a Modulus that is not Base64.
//   Key NoExponent: a public key without Exponent.
//   Key ExponentNotBase64: an Exponent that is not Base64.
//   Key DNotBase64: a public key with a D that is not Base64.
//   Key ModulusNotBase64NoExponent: a Modulus that is not Base64, and no Exponent.
//   Key ModulusAndExponentNotBase64: a Modulus and an Exponent that are not Base64.
//   Key NoModulusExponentNotBase64: no Modulus, and an Exponent that is not Base64.
//   Key NoModulusDNotBase64: no Modulus, and a D that is not Base64.
//   Key NoExponentDNotBase64: no Exponent, and a D that is not Base64.
//   Key OnlyDNotBase64: no Modulus and no Exponent, and a D that is not Base64.
//   Key EmptyModulusNoExponent: an empty Modulus, and no Exponent.
//   Key ShortModulusNoExponent: a Modulus of three bytes, and no Exponent.
//   Key ShortModulusDNotBase64: a Modulus of three bytes, and a D that is not Base64.
//   Key PNotBase64: a public key with a P that is not Base64.
//   Key QNotBase64: a public key with a Q that is not Base64.
//   Key DPNotBase64: a public key with a DP that is not Base64.
//   Key DQNotBase64: a public key with a DQ that is not Base64.
//   Key InverseQNotBase64: a public key with an InverseQ that is not Base64.
//   Key ModulusOneCharacter: a Modulus of one Base64 character.
//   Key ModulusThreePaddings: a Modulus with three padding characters.
//   Key ModulusNoPadding: a valid public key whose Modulus has no padding characters.
//   Key ModulusWithComment: a comment in front of a Modulus that is not Base64.
//   Key TwoModulusFirstNotBase64: a Modulus that is not Base64 in front of a valid one.
//   Key OneLevelDeeper: a valid public key inside another root element.
//   Key LowerCaseModulus: a valid public key whose Modulus element is written in lower case.
//   Key DocType: a document type in front of the root element without content.
//   Key TextAfterRoot: a valid public key with a letter behind the end tag.
//   Key ByteOrderMark: a byte order mark in front of a valid public key.
//   Key BlankBeforeDeclaration: a blank in front of the XML declaration of a valid public key.
//   Key LineFeedBeforeDeclaration: a line feed in front of the XML declaration of a valid public key.
//   Key PublicOnly: a valid public key.
//   Key Valid: a valid private key (control).
//   Raises_*: the statement under asserterror instead of in a TryFunction.
//   *_RoundTrip: Verify gets the signature, and Decrypt the cipher text, that the Sign or Encrypt call made with the same key. In the other
//     Verify tests the signature is the text 'abc'.
// Results (BC 27.5, 28.5 and 29.0 gave the same values, on Linux containers):
//   A text that is not XML, and an empty one: "The provided XML could not be read." A key without a Modulus or Exponent element: an error about the
//     encoding of that parameter. A part that is not Base64: the error of the Base-64 conversion. The text starts with "A call to
//     System.Security.Cryptography.<class>.FromXmlString failed with this message:", and the code is DotNetInvoke with the name of the exception.
//   The class is RSAWrapper for codeunit RSA and for the call with a padding, RSACryptoServiceProvider for the others.
//   A key with two faults gives one error: that of the Modulus (missing, or not Base64) before that of a missing Exponent, and that of a missing
//     Exponent before that of a D that is not Base64. A Modulus that is empty or three bytes long does not hide the fault of a later part.
//   After the caught error the OutStream is empty, the codeunit variable holds a new key pair (*_KeyReplaced), and it signs with a valid key.
//   Not confirmed by BC yet: the *_RoundTrip_* tests and RsaEncrypt_OtherRoot_*.
// Not measured: errors with a text of the operating system's crypto library. These are a signature with a public key only, a Modulus that is empty or
//   three bytes long, a D without the primes, and Decrypt of data that no key encrypted. They need a reading on Windows too.
// BC versions: 27, 28, 29

codeunit 80090 "NET RSA Key Xml Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    local procedure NewPublicKey() PublicKey: Text
    var
        RSACryptoServiceProvider: Codeunit RSACryptoServiceProvider;
        PrivateKey: SecretText;
    begin
        RSACryptoServiceProvider.CreateRSAKeyPair(PublicKey, PrivateKey);
    end;

    local procedure NewPrivateKey(): SecretText
    var
        RSA: Codeunit RSA;
    begin
        RSA.InitializeRSA(2048);
        exit(RSA.ToSecretXmlString(true));
    end;

    local procedure KeyOf(Shape: Text): SecretText
    var
        KeyText: Text;
    begin
        if Shape = 'Valid' then
            exit(NewPrivateKey());
        KeyText := KeyTextOf(Shape);
        exit(KeyText);
    end;

    local procedure KeyTextOf(Shape: Text): Text
    var
        Pub: Text;
    begin
        Pub := NewPublicKey();
        case Shape of
            'Empty':
                exit('');
            'Blank':
                exit(' ');
            'PlainText':
                exit('abc');
            'NotClosed':
                exit('<RSAKeyValue>');
            'OtherRoot':
                exit(ReplaceIn(Pub, 'RSAKeyValue', 'OtherKey'));
            'RootOnly':
                exit('<RSAKeyValue/>');
            'UnknownChild':
                exit('<RSAKeyValue><Invalid>Data</Invalid></RSAKeyValue>');
            'NoModulus':
                exit('<RSAKeyValue><Exponent>AQAB</Exponent></RSAKeyValue>');
            'ModulusNotBase64':
                exit('<RSAKeyValue><Modulus>!!!</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>');
            'NoExponent':
                exit(ReplaceIn(Pub, '<Exponent>AQAB</Exponent>', ''));
            'ExponentNotBase64':
                exit(ReplaceIn(Pub, 'AQAB</Exponent>', '!!!</Exponent>'));
            'DNotBase64':
                exit(ReplaceIn(Pub, '</RSAKeyValue>', '<D>!!!</D></RSAKeyValue>'));
            'PublicOnly':
                exit(Pub);
            'ModulusNotBase64NoExponent':
                exit('<RSAKeyValue><Modulus>!!!</Modulus></RSAKeyValue>');
            'ModulusAndExponentNotBase64':
                exit('<RSAKeyValue><Modulus>!!!</Modulus><Exponent>!!!</Exponent></RSAKeyValue>');
            'NoModulusExponentNotBase64':
                exit('<RSAKeyValue><Exponent>!!!</Exponent></RSAKeyValue>');
            'NoModulusDNotBase64':
                exit('<RSAKeyValue><Exponent>AQAB</Exponent><D>!!!</D></RSAKeyValue>');
            'NoExponentDNotBase64':
                exit(ReplaceIn(Pub, '<Exponent>AQAB</Exponent>', '<D>!!!</D>'));
            'OnlyDNotBase64':
                exit('<RSAKeyValue><D>!!!</D></RSAKeyValue>');
            'EmptyModulusNoExponent':
                exit('<RSAKeyValue><Modulus></Modulus></RSAKeyValue>');
            'ShortModulusNoExponent':
                exit('<RSAKeyValue><Modulus>AQAB</Modulus></RSAKeyValue>');
            'ShortModulusDNotBase64':
                exit('<RSAKeyValue><Modulus>AQAB</Modulus><Exponent>AQAB</Exponent><D>!!!</D></RSAKeyValue>');
            'PNotBase64':
                exit(ReplaceIn(Pub, '</RSAKeyValue>', '<P>!!!</P></RSAKeyValue>'));
            'QNotBase64':
                exit(ReplaceIn(Pub, '</RSAKeyValue>', '<Q>!!!</Q></RSAKeyValue>'));
            'DPNotBase64':
                exit(ReplaceIn(Pub, '</RSAKeyValue>', '<DP>!!!</DP></RSAKeyValue>'));
            'DQNotBase64':
                exit(ReplaceIn(Pub, '</RSAKeyValue>', '<DQ>!!!</DQ></RSAKeyValue>'));
            'InverseQNotBase64':
                exit(ReplaceIn(Pub, '</RSAKeyValue>', '<InverseQ>!!!</InverseQ></RSAKeyValue>'));
            'ModulusOneCharacter':
                exit('<RSAKeyValue><Modulus>A</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>');
            'ModulusThreePaddings':
                exit('<RSAKeyValue><Modulus>A===</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>');
            'ModulusNoPadding':
                exit(ReplaceIn(Pub, '=</Modulus>', '</Modulus>').Replace('=</Modulus>', '</Modulus>'));
            'ModulusWithComment':
                exit('<RSAKeyValue><Modulus><!-- a -->!!!</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>');
            'TwoModulusFirstNotBase64':
                exit(ReplaceIn(Pub, '<Modulus>', '<Modulus>!!!</Modulus><Modulus>'));
            'OneLevelDeeper':
                exit('<Keys>' + Pub + '</Keys>');
            'LowerCaseModulus':
                exit(ReplaceIn(Pub, 'Modulus>', 'modulus>'));
            'DocType':
                exit('<!DOCTYPE RSAKeyValue><RSAKeyValue/>');
            'TextAfterRoot':
                exit(Pub + 'x');
            'ByteOrderMark':
                exit(CharText(65279) + Pub);
            'BlankBeforeDeclaration':
                exit(' <?xml version="1.0"?>' + Pub);
            'LineFeedBeforeDeclaration':
                exit(CharText(10) + '<?xml version="1.0"?>' + Pub);
        end;
        Error('Unknown key shape %1', Shape);
    end;

    local procedure ReplaceIn(KeyText: Text; OldText: Text; NewText: Text): Text
    begin
        if not KeyText.Contains(OldText) then
            Error('The public key does not contain %1', OldText);
        exit(KeyText.Replace(OldText, NewText));
    end;

    local procedure WriteText(var Blob: Codeunit "Temp Blob")
    var
        OutStr: OutStream;
    begin
        Blob.CreateOutStream(OutStr);
        OutStr.WriteText('abc');
    end;

    [TryFunction]
    local procedure TryCall(CallName: Text; KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var SignatureBlob: Codeunit "Temp Blob"; var OutBlob: Codeunit "Temp Blob"; var Outcome: Text)
    begin
        DoCall(CallName, KeyXml, InBlob, SignatureBlob, OutBlob, Outcome);
    end;

    local procedure DoCall(CallName: Text; KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var SignatureBlob: Codeunit "Temp Blob"; var OutBlob: Codeunit "Temp Blob"; var Outcome: Text)
    var
        CryptographyManagement: Codeunit "Cryptography Management";
        RSA: Codeunit RSA;
        RSACryptoServiceProvider: Codeunit RSACryptoServiceProvider;
        SignatureKey: Codeunit "Signature Key";
        InStr: InStream;
        InStr2: InStream;
        OutStr: OutStream;
        Verified: Boolean;
    begin
        InBlob.CreateInStream(InStr);
        SignatureBlob.CreateInStream(InStr2);
        OutBlob.CreateOutStream(OutStr);
        case CallName of
            'CmSignPss':
                CryptographyManagement.SignData('abc', KeyXml, Enum::"Hash Algorithm"::SHA256, Enum::"RSA Signature Padding"::Pss, OutStr);
            'CmSign':
                CryptographyManagement.SignData('abc', KeyXml, Enum::"Hash Algorithm"::SHA256, OutStr);
            'CmVerify':
                begin
                    SignatureKey.FromXmlString(KeyXml);
                    Verified := CryptographyManagement.VerifyData('abc', SignatureKey, Enum::"Hash Algorithm"::SHA256, InStr2);
                end;
            'RsaSign':
                RSA.SignData(KeyXml, InStr, Enum::"Hash Algorithm"::SHA256, Enum::"RSA Signature Padding"::Pss, OutStr);
            'RsaVerify':
                Verified := RSA.VerifyData(KeyXml, InStr, Enum::"Hash Algorithm"::SHA256, Enum::"RSA Signature Padding"::Pss, InStr2);
            'RsaEncrypt':
                RSA.Encrypt(KeyXml, InStr, true, OutStr);
            'RsaDecrypt':
                RSA.Decrypt(KeyXml, InStr, true, OutStr);
            'CspSign':
                RSACryptoServiceProvider.SignData(KeyXml, InStr, Enum::"Hash Algorithm"::SHA256, OutStr);
            'CspVerify':
                Verified := RSACryptoServiceProvider.VerifyData(KeyXml, InStr, Enum::"Hash Algorithm"::SHA256, InStr2);
            'CspEncrypt':
                RSACryptoServiceProvider.Encrypt(KeyXml, InStr, true, OutStr);
            'CspDecrypt':
                RSACryptoServiceProvider.Decrypt(KeyXml, InStr, true, OutStr);
        end;
        Outcome := 'length ' + Format(OutBlob.Length()) + ' verified ' + Format(Verified, 0, 9);
    end;

    local procedure ObserveCall(CallName: Text; Shape: Text; var Observer: Codeunit "Probe Observer")
    var
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
    begin
        WriteText(InBlob);
        ObserveOne(CallName, KeyOf(Shape), InBlob, InBlob, OutBlob, Observer);
    end;

    local procedure ObserveRoundTrip(FirstCall: Text; SecondCall: Text; var Observer: Codeunit "Probe Observer")
    var
        InBlob: Codeunit "Temp Blob";
        FirstBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
        KeyXml: SecretText;
        Outcome: Text;
    begin
        WriteText(InBlob);
        KeyXml := KeyOf('Valid');
        DoCall(FirstCall, KeyXml, InBlob, InBlob, FirstBlob, Outcome);
        if SecondCall.EndsWith('Decrypt') then
            ObserveOne(SecondCall, KeyXml, FirstBlob, FirstBlob, OutBlob, Observer)
        else
            ObserveOne(SecondCall, KeyXml, InBlob, FirstBlob, OutBlob, Observer);
    end;

    local procedure ObserveOne(CallName: Text; KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var SignatureBlob: Codeunit "Temp Blob"; var OutBlob: Codeunit "Temp Blob"; var Observer: Codeunit "Probe Observer")
    var
        Outcome: Text;
    begin
        ClearLastError();
        if TryCall(CallName, KeyXml, InBlob, SignatureBlob, OutBlob, Outcome) then
            Observer.Observe('result', Outcome)
        else
            Observer.ObserveError('error');
    end;

    [Test]
    procedure CmSignPss_Empty_XmlNotRead()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_Blank_XmlNotRead()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with one space: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'Blank', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_PlainText_XmlNotRead()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_NotClosed_XmlNotRead()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with XML without the end tag: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'NotClosed', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_RootOnly_ModulusMissing()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with the root element without content: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'RootOnly', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_UnknownChild_ModulusMissing()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_NoModulus_ModulusMissing()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with a public key without Modulus: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'NoModulus', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_ModulusNotBase64_NotBase64()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_NoExponent_ExponentMissing()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with a public key without Exponent: error about the encoding of the Exponent parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'NoExponent', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Exponent'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_ExponentNotBase64_NotBase64()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with an Exponent that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'ExponentNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_DNotBase64_NotBase64()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with a public key with a D that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'DNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CmSignPss_Valid_Length256()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with a valid private key (control): no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSignPss', 'Valid', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure RsaEncrypt_OtherRoot_Length256()
    // CLAIM: RSA.Encrypt with the elements of a valid public key in another root element: no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaEncrypt', 'OtherRoot', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CmSign_Empty_XmlNotRead()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, OutStream) with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSign', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSign_PlainText_XmlNotRead()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, OutStream) with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSign', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSign_UnknownChild_ModulusMissing()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, OutStream) with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSign', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmSign_ModulusNotBase64_NotBase64()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, OutStream) with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSign', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CmSign_Valid_Length256()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, OutStream) with a valid private key (control): no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmSign', 'Valid', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CmVerify_Empty_XmlNotRead()
    // CLAIM: "Signature Key".FromXmlString(key), then Cryptography Management.VerifyData(Text, "Signature Key", SHA256, InStream) with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmVerify', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmVerify_PlainText_XmlNotRead()
    // CLAIM: "Signature Key".FromXmlString(key), then Cryptography Management.VerifyData(Text, "Signature Key", SHA256, InStream) with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmVerify', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmVerify_UnknownChild_ModulusMissing()
    // CLAIM: "Signature Key".FromXmlString(key), then Cryptography Management.VerifyData(Text, "Signature Key", SHA256, InStream) with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmVerify', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CmVerify_ModulusNotBase64_NotBase64()
    // CLAIM: "Signature Key".FromXmlString(key), then Cryptography Management.VerifyData(Text, "Signature Key", SHA256, InStream) with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmVerify', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CmVerify_PublicOnly_NotVerified()
    // CLAIM: "Signature Key".FromXmlString(key), then Cryptography Management.VerifyData(Text, "Signature Key", SHA256, InStream) with a valid public key: no error, and the signature is not verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmVerify', 'PublicOnly', Observer);
        Observer.Expect('result', 'length 0 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CmVerify_Valid_NotVerified()
    // CLAIM: "Signature Key".FromXmlString(key), then Cryptography Management.VerifyData(Text, "Signature Key", SHA256, InStream) with a valid private key (control): no error, and the signature is not verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CmVerify', 'Valid', Observer);
        Observer.Expect('result', 'length 0 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_Empty_XmlNotRead()
    // CLAIM: RSA.SignData with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_PlainText_XmlNotRead()
    // CLAIM: RSA.SignData with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_UnknownChild_ModulusMissing()
    // CLAIM: RSA.SignData with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ModulusNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_Valid_Length256()
    // CLAIM: RSA.SignData with a valid private key (control): no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'Valid', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure RsaVerify_Empty_XmlNotRead()
    // CLAIM: RSA.VerifyData with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaVerify', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaVerify_PlainText_XmlNotRead()
    // CLAIM: RSA.VerifyData with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaVerify', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaVerify_UnknownChild_ModulusMissing()
    // CLAIM: RSA.VerifyData with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaVerify', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaVerify_ModulusNotBase64_NotBase64()
    // CLAIM: RSA.VerifyData with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaVerify', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaVerify_PublicOnly_NotVerified()
    // CLAIM: RSA.VerifyData with a valid public key: no error, and the signature is not verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaVerify', 'PublicOnly', Observer);
        Observer.Expect('result', 'length 0 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure RsaVerify_Valid_NotVerified()
    // CLAIM: RSA.VerifyData with a valid private key (control): no error, and the signature is not verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaVerify', 'Valid', Observer);
        Observer.Expect('result', 'length 0 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure RsaEncrypt_Empty_XmlNotRead()
    // CLAIM: RSA.Encrypt with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaEncrypt', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaEncrypt_PlainText_XmlNotRead()
    // CLAIM: RSA.Encrypt with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaEncrypt', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaEncrypt_UnknownChild_ModulusMissing()
    // CLAIM: RSA.Encrypt with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaEncrypt', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaEncrypt_ModulusNotBase64_NotBase64()
    // CLAIM: RSA.Encrypt with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaEncrypt', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaEncrypt_PublicOnly_Length256()
    // CLAIM: RSA.Encrypt with a valid public key: no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaEncrypt', 'PublicOnly', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure RsaEncrypt_Valid_Length256()
    // CLAIM: RSA.Encrypt with a valid private key (control): no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaEncrypt', 'Valid', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure RsaDecrypt_Empty_XmlNotRead()
    // CLAIM: RSA.Decrypt with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaDecrypt', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaDecrypt_PlainText_XmlNotRead()
    // CLAIM: RSA.Decrypt with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaDecrypt', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaDecrypt_UnknownChild_ModulusMissing()
    // CLAIM: RSA.Decrypt with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaDecrypt', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaDecrypt_ModulusNotBase64_NotBase64()
    // CLAIM: RSA.Decrypt with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaDecrypt', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_Empty_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.SignData with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_PlainText_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.SignData with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_UnknownChild_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ModulusNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_Valid_Length256()
    // CLAIM: RSACryptoServiceProvider.SignData with a valid private key (control): no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'Valid', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CspVerify_Empty_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.VerifyData with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspVerify', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspVerify_PlainText_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.VerifyData with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspVerify', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspVerify_UnknownChild_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.VerifyData with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspVerify', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspVerify_ModulusNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.VerifyData with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspVerify', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspVerify_PublicOnly_NotVerified()
    // CLAIM: RSACryptoServiceProvider.VerifyData with a valid public key: no error, and the signature is not verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspVerify', 'PublicOnly', Observer);
        Observer.Expect('result', 'length 0 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CspVerify_Valid_NotVerified()
    // CLAIM: RSACryptoServiceProvider.VerifyData with a valid private key (control): no error, and the signature is not verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspVerify', 'Valid', Observer);
        Observer.Expect('result', 'length 0 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CspEncrypt_Empty_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.Encrypt with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspEncrypt', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspEncrypt_PlainText_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.Encrypt with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspEncrypt', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspEncrypt_UnknownChild_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.Encrypt with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspEncrypt', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspEncrypt_ModulusNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.Encrypt with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspEncrypt', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspEncrypt_PublicOnly_Length256()
    // CLAIM: RSACryptoServiceProvider.Encrypt with a valid public key: no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspEncrypt', 'PublicOnly', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CspEncrypt_Valid_Length256()
    // CLAIM: RSACryptoServiceProvider.Encrypt with a valid private key (control): no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspEncrypt', 'Valid', Observer);
        Observer.Expect('result', 'length 256 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CspDecrypt_Empty_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.Decrypt with an empty text: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspDecrypt', 'Empty', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspDecrypt_PlainText_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.Decrypt with text that is not XML: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspDecrypt', 'PlainText', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspDecrypt_UnknownChild_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.Decrypt with the root element with an unknown element only: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspDecrypt', 'UnknownChild', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspDecrypt_ModulusNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.Decrypt with a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspDecrypt', 'ModulusNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CmVerify_RoundTrip_Verified()
    // CLAIM: "Signature Key".FromXmlString(key), then Cryptography Management.VerifyData(Text, "Signature Key", SHA256, InStream) on the output of the call CmSign with the same valid key: the signature is verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveRoundTrip('CmSign', 'CmVerify', Observer);
        Observer.Expect('result', 'length 0 verified true');
        Observer.Verify();
    end;

    [Test]
    procedure RsaVerify_RoundTrip_Verified()
    // CLAIM: RSA.VerifyData on the output of the call RsaSign with the same valid key: the signature is verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveRoundTrip('RsaSign', 'RsaVerify', Observer);
        Observer.Expect('result', 'length 0 verified true');
        Observer.Verify();
    end;

    [Test]
    procedure CspVerify_RoundTrip_Verified()
    // CLAIM: RSACryptoServiceProvider.VerifyData on the output of the call CspSign with the same valid key: the signature is verified.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveRoundTrip('CspSign', 'CspVerify', Observer);
        Observer.Expect('result', 'length 0 verified true');
        Observer.Verify();
    end;

    [Test]
    procedure RsaDecrypt_RoundTrip_Length3()
    // CLAIM: RSA.Decrypt on the output of the call RsaEncrypt with the same valid key: no error, and 3 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveRoundTrip('RsaEncrypt', 'RsaDecrypt', Observer);
        Observer.Expect('result', 'length 3 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure CspDecrypt_RoundTrip_Length3()
    // CLAIM: RSACryptoServiceProvider.Decrypt on the output of the call CspEncrypt with the same valid key: no error, and 3 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveRoundTrip('CspEncrypt', 'CspDecrypt', Observer);
        Observer.Expect('result', 'length 3 verified false');
        Observer.Verify();
    end;

    [Test]
    procedure Raises_CmSignPss_Empty_XmlNotRead()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with an empty text, under asserterror: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
        KeyXml: SecretText;
        Outcome: Text;
    begin
        KeyXml := KeyOf('Empty');
        WriteText(InBlob);
        ClearLastError();
        asserterror DoCall('CmSignPss', KeyXml, InBlob, InBlob, OutBlob, Outcome);
        Observer.ObserveError('error');
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure Raises_CmSignPss_UnknownChild_ModulusMissing()
    // CLAIM: Cryptography Management.SignData(Text, key, SHA256, Pss, OutStream) with the root element with an unknown element only, under asserterror: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
        KeyXml: SecretText;
        Outcome: Text;
    begin
        KeyXml := KeyOf('UnknownChild');
        WriteText(InBlob);
        ClearLastError();
        asserterror DoCall('CmSignPss', KeyXml, InBlob, InBlob, OutBlob, Outcome);
        Observer.ObserveError('error');
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    local procedure CharText(CharacterCode: Integer) Result: Text[1]
    begin
        Result[1] := CharacterCode;
    end;

    [TryFunction]
    local procedure TryRsaSign(var RSA: Codeunit RSA; KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var OutBlob: Codeunit "Temp Blob")
    begin
        RsaSign(RSA, KeyXml, InBlob, OutBlob);
    end;

    local procedure RsaSign(var RSA: Codeunit RSA; KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var OutBlob: Codeunit "Temp Blob")
    var
        InStr: InStream;
        OutStr: OutStream;
    begin
        InBlob.CreateInStream(InStr);
        OutBlob.CreateOutStream(OutStr);
        RSA.SignData(KeyXml, InStr, Enum::"Hash Algorithm"::SHA256, Enum::"RSA Signature Padding"::Pss, OutStr);
    end;

    [TryFunction]
    local procedure TryCspSign(var RSACryptoServiceProvider: Codeunit RSACryptoServiceProvider; KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var OutBlob: Codeunit "Temp Blob")
    begin
        CspSign(RSACryptoServiceProvider, KeyXml, InBlob, OutBlob);
    end;

    local procedure CspSign(var RSACryptoServiceProvider: Codeunit RSACryptoServiceProvider; KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var OutBlob: Codeunit "Temp Blob")
    var
        InStr: InStream;
        OutStr: OutStream;
    begin
        InBlob.CreateInStream(InStr);
        OutBlob.CreateOutStream(OutStr);
        RSACryptoServiceProvider.SignData(KeyXml, InStr, Enum::"Hash Algorithm"::SHA256, OutStr);
    end;

    [Test]
    procedure CspSign_Blank_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.SignData with one space: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'Blank', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_NotClosed_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.SignData with XML without the end tag: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'NotClosed', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_RootOnly_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with the root element without content: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'RootOnly', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_NoModulus_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with a public key without Modulus: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'NoModulus', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_NoExponent_ExponentMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with a public key without Exponent: error about the encoding of the Exponent parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'NoExponent', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Exponent'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ExponentNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with an Exponent that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ExponentNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_DNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a public key with a D that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'DNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ModulusNotBase64NoExponent_NotBase64()
    // CLAIM: RSA.SignData with a Modulus that is not Base64, and no Exponent: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ModulusNotBase64NoExponent', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ModulusNotBase64NoExponent_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a Modulus that is not Base64, and no Exponent: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ModulusNotBase64NoExponent', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ModulusAndExponentNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a Modulus and an Exponent that are not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ModulusAndExponentNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ModulusAndExponentNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a Modulus and an Exponent that are not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ModulusAndExponentNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_NoModulusExponentNotBase64_ModulusMissing()
    // CLAIM: RSA.SignData with no Modulus, and an Exponent that is not Base64: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'NoModulusExponentNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_NoModulusExponentNotBase64_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with no Modulus, and an Exponent that is not Base64: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'NoModulusExponentNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_NoModulusDNotBase64_ModulusMissing()
    // CLAIM: RSA.SignData with no Modulus, and a D that is not Base64: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'NoModulusDNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_NoModulusDNotBase64_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with no Modulus, and a D that is not Base64: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'NoModulusDNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_NoExponentDNotBase64_ExponentMissing()
    // CLAIM: RSA.SignData with no Exponent, and a D that is not Base64: error about the encoding of the Exponent parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'NoExponentDNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Exponent'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_NoExponentDNotBase64_ExponentMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with no Exponent, and a D that is not Base64: error about the encoding of the Exponent parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'NoExponentDNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Exponent'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_OnlyDNotBase64_ModulusMissing()
    // CLAIM: RSA.SignData with no Modulus and no Exponent, and a D that is not Base64: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'OnlyDNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_OnlyDNotBase64_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with no Modulus and no Exponent, and a D that is not Base64: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'OnlyDNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_EmptyModulusNoExponent_ExponentMissing()
    // CLAIM: RSA.SignData with an empty Modulus, and no Exponent: error about the encoding of the Exponent parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'EmptyModulusNoExponent', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Exponent'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_EmptyModulusNoExponent_ExponentMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with an empty Modulus, and no Exponent: error about the encoding of the Exponent parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'EmptyModulusNoExponent', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Exponent'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ShortModulusNoExponent_ExponentMissing()
    // CLAIM: RSA.SignData with a Modulus of three bytes, and no Exponent: error about the encoding of the Exponent parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ShortModulusNoExponent', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Exponent'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ShortModulusNoExponent_ExponentMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with a Modulus of three bytes, and no Exponent: error about the encoding of the Exponent parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ShortModulusNoExponent', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Exponent'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ShortModulusDNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a Modulus of three bytes, and a D that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ShortModulusDNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ShortModulusDNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a Modulus of three bytes, and a D that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ShortModulusDNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_PNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a public key with a P that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'PNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_PNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a public key with a P that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'PNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_QNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a public key with a Q that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'QNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_QNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a public key with a Q that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'QNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_DPNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a public key with a DP that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'DPNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_DPNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a public key with a DP that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'DPNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_DQNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a public key with a DQ that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'DQNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_DQNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a public key with a DQ that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'DQNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_InverseQNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a public key with an InverseQ that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'InverseQNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_InverseQNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a public key with an InverseQ that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'InverseQNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ModulusOneCharacter_NotBase64()
    // CLAIM: RSA.SignData with a Modulus of one Base64 character: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ModulusOneCharacter', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ModulusOneCharacter_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a Modulus of one Base64 character: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ModulusOneCharacter', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ModulusThreePaddings_NotBase64()
    // CLAIM: RSA.SignData with a Modulus with three padding characters: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ModulusThreePaddings', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ModulusThreePaddings_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a Modulus with three padding characters: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ModulusThreePaddings', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ModulusNoPadding_NotBase64()
    // CLAIM: RSA.SignData with a valid public key whose Modulus has no padding characters: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ModulusNoPadding', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ModulusNoPadding_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a valid public key whose Modulus has no padding characters: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ModulusNoPadding', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ModulusWithComment_NotBase64()
    // CLAIM: RSA.SignData with a comment in front of a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ModulusWithComment', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ModulusWithComment_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a comment in front of a Modulus that is not Base64: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ModulusWithComment', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_TwoModulusFirstNotBase64_NotBase64()
    // CLAIM: RSA.SignData with a Modulus that is not Base64 in front of a valid one: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'TwoModulusFirstNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_TwoModulusFirstNotBase64_NotBase64()
    // CLAIM: RSACryptoServiceProvider.SignData with a Modulus that is not Base64 in front of a valid one: error about a text that is not Base-64.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'TwoModulusFirstNotBase64', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The input is not a valid Base-64 string as it contains a non-base 64 character, more than two padding characters, or an illegal character among the padding characters.');
        Observer.Expect('error|code', 'DotNetInvoke:Format');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_OneLevelDeeper_ModulusMissing()
    // CLAIM: RSA.SignData with a valid public key inside another root element: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'OneLevelDeeper', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_OneLevelDeeper_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with a valid public key inside another root element: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'OneLevelDeeper', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_LowerCaseModulus_ModulusMissing()
    // CLAIM: RSA.SignData with a valid public key whose Modulus element is written in lower case: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'LowerCaseModulus', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_LowerCaseModulus_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with a valid public key whose Modulus element is written in lower case: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'LowerCaseModulus', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_DocType_ModulusMissing()
    // CLAIM: RSA.SignData with a document type in front of the root element without content: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'DocType', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_DocType_ModulusMissing()
    // CLAIM: RSACryptoServiceProvider.SignData with a document type in front of the root element without content: error about the encoding of the Modulus parameter.
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'DocType', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: Input string does not contain a valid encoding of the ''RSA'' ''Modulus'' parameter.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_TextAfterRoot_XmlNotRead()
    // CLAIM: RSA.SignData with a valid public key with a letter behind the end tag: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'TextAfterRoot', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_TextAfterRoot_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.SignData with a valid public key with a letter behind the end tag: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'TextAfterRoot', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_ByteOrderMark_XmlNotRead()
    // CLAIM: RSA.SignData with a byte order mark in front of a valid public key: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'ByteOrderMark', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_ByteOrderMark_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.SignData with a byte order mark in front of a valid public key: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'ByteOrderMark', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_BlankBeforeDeclaration_XmlNotRead()
    // CLAIM: RSA.SignData with a blank in front of the XML declaration of a valid public key: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'BlankBeforeDeclaration', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_BlankBeforeDeclaration_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.SignData with a blank in front of the XML declaration of a valid public key: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'BlankBeforeDeclaration', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_LineFeedBeforeDeclaration_XmlNotRead()
    // CLAIM: RSA.SignData with a line feed in front of the XML declaration of a valid public key: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('RsaSign', 'LineFeedBeforeDeclaration', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSAWrapper.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_LineFeedBeforeDeclaration_XmlNotRead()
    // CLAIM: RSACryptoServiceProvider.SignData with a line feed in front of the XML declaration of a valid public key: error "The provided XML could not be read."
    var
        Observer: Codeunit "Probe Observer";
    begin
        ObserveCall('CspSign', 'LineFeedBeforeDeclaration', Observer);
        Observer.Expect('error|text', 'A call to System.Security.Cryptography.RSACryptoServiceProvider.FromXmlString failed with this message: The provided XML could not be read.');
        Observer.Expect('error|code', 'DotNetInvoke:Cryptographic');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_UnknownChild_NoOutput()
    // CLAIM: RSA.SignData with the root element with an unknown element only: the caught call has written nothing to the OutStream.
    var
        Observer: Codeunit "Probe Observer";
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
        Outcome: Text;
    begin
        WriteText(InBlob);
        Observer.Observe('accepted', Format(TryCall('RsaSign', KeyOf('UnknownChild'), InBlob, InBlob, OutBlob, Outcome), 0, 9));
        Observer.Observe('output length', Format(OutBlob.Length()));
        Observer.Expect('accepted', 'false');
        Observer.Expect('output length', '0');
        Observer.Verify();
    end;

    [Test]
    procedure RsaEncrypt_UnknownChild_NoOutput()
    // CLAIM: RSA.Encrypt with the root element with an unknown element only: the caught call has written nothing to the OutStream.
    var
        Observer: Codeunit "Probe Observer";
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
        Outcome: Text;
    begin
        WriteText(InBlob);
        Observer.Observe('accepted', Format(TryCall('RsaEncrypt', KeyOf('UnknownChild'), InBlob, InBlob, OutBlob, Outcome), 0, 9));
        Observer.Observe('output length', Format(OutBlob.Length()));
        Observer.Expect('accepted', 'false');
        Observer.Expect('output length', '0');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_UnknownChild_NoOutput()
    // CLAIM: RSACryptoServiceProvider.SignData with the root element with an unknown element only: the caught call has written nothing to the OutStream.
    var
        Observer: Codeunit "Probe Observer";
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
        Outcome: Text;
    begin
        WriteText(InBlob);
        Observer.Observe('accepted', Format(TryCall('CspSign', KeyOf('UnknownChild'), InBlob, InBlob, OutBlob, Outcome), 0, 9));
        Observer.Observe('output length', Format(OutBlob.Length()));
        Observer.Expect('accepted', 'false');
        Observer.Expect('output length', '0');
        Observer.Verify();
    end;

    [Test]
    procedure CspEncrypt_UnknownChild_NoOutput()
    // CLAIM: RSACryptoServiceProvider.Encrypt with the root element with an unknown element only: the caught call has written nothing to the OutStream.
    var
        Observer: Codeunit "Probe Observer";
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
        Outcome: Text;
    begin
        WriteText(InBlob);
        Observer.Observe('accepted', Format(TryCall('CspEncrypt', KeyOf('UnknownChild'), InBlob, InBlob, OutBlob, Outcome), 0, 9));
        Observer.Observe('output length', Format(OutBlob.Length()));
        Observer.Expect('accepted', 'false');
        Observer.Expect('output length', '0');
        Observer.Verify();
    end;

    [Test]
    procedure RsaSign_UnknownChild_KeyReplaced()
    // CLAIM: after the caught error of RSA.SignData with a broken key, the codeunit variable holds another key pair than the one it had made before:
    //   that key does not verify a signature of the earlier one. The earlier key verifies it (control).
    var
        Observer: Codeunit "Probe Observer";
        RSA: Codeunit RSA;
        InBlob: Codeunit "Temp Blob";
        FailedBlob: Codeunit "Temp Blob";
        SignatureBlob: Codeunit "Temp Blob";
        KeyBefore: SecretText;
        KeyAfter: SecretText;
    begin
        WriteText(InBlob);
        RSA.InitializeRSA(2048);
        KeyBefore := RSA.ToSecretXmlString(true);
        Observer.Observe('accepted', Format(TryRsaSign(RSA, KeyOf('UnknownChild'), InBlob, FailedBlob), 0, 9));
        KeyAfter := RSA.ToSecretXmlString(true);
        RsaSign(RSA, KeyBefore, InBlob, SignatureBlob);
        Observer.Observe('verified by the key before', Format(RsaSignVerifies(KeyBefore, InBlob, SignatureBlob), 0, 9));
        Observer.Observe('verified by the key after', Format(RsaSignVerifies(KeyAfter, InBlob, SignatureBlob), 0, 9));
        Observer.Expect('accepted', 'false');
        Observer.Expect('verified by the key before', 'true');
        Observer.Expect('verified by the key after', 'false');
        Observer.Verify();
    end;

    local procedure RsaSignVerifies(KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var SignatureBlob: Codeunit "Temp Blob"): Boolean
    var
        RSA: Codeunit RSA;
        InStr: InStream;
        InStr2: InStream;
    begin
        InBlob.CreateInStream(InStr);
        SignatureBlob.CreateInStream(InStr2);
        exit(RSA.VerifyData(KeyXml, InStr, Enum::"Hash Algorithm"::SHA256, Enum::"RSA Signature Padding"::Pss, InStr2));
    end;

    [Test]
    procedure RsaSign_UnknownChild_ThenValidKey_Length256()
    // CLAIM: RSA.SignData with a valid key, on the codeunit variable whose call with a broken key failed before: no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
        RSA: Codeunit RSA;
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
    begin
        WriteText(InBlob);
        Observer.Observe('accepted', Format(TryRsaSign(RSA, KeyOf('UnknownChild'), InBlob, OutBlob), 0, 9));
        RsaSign(RSA, KeyOf('Valid'), InBlob, OutBlob);
        Observer.Observe('output length', Format(OutBlob.Length()));
        Observer.Expect('accepted', 'false');
        Observer.Expect('output length', '256');
        Observer.Verify();
    end;

    [Test]
    procedure CspSign_UnknownChild_KeyReplaced()
    // CLAIM: after the caught error of RSACryptoServiceProvider.SignData with a broken key, the codeunit variable holds another key pair than the one it had made before:
    //   that key does not verify a signature of the earlier one. The earlier key verifies it (control).
    var
        Observer: Codeunit "Probe Observer";
        RSACryptoServiceProvider: Codeunit RSACryptoServiceProvider;
        InBlob: Codeunit "Temp Blob";
        FailedBlob: Codeunit "Temp Blob";
        SignatureBlob: Codeunit "Temp Blob";
        KeyBefore: SecretText;
        KeyAfter: SecretText;
    begin
        WriteText(InBlob);
        RSACryptoServiceProvider.InitializeRSA(2048);
        KeyBefore := RSACryptoServiceProvider.ToSecretXmlString(true);
        Observer.Observe('accepted', Format(TryCspSign(RSACryptoServiceProvider, KeyOf('UnknownChild'), InBlob, FailedBlob), 0, 9));
        KeyAfter := RSACryptoServiceProvider.ToSecretXmlString(true);
        CspSign(RSACryptoServiceProvider, KeyBefore, InBlob, SignatureBlob);
        Observer.Observe('verified by the key before', Format(CspSignVerifies(KeyBefore, InBlob, SignatureBlob), 0, 9));
        Observer.Observe('verified by the key after', Format(CspSignVerifies(KeyAfter, InBlob, SignatureBlob), 0, 9));
        Observer.Expect('accepted', 'false');
        Observer.Expect('verified by the key before', 'true');
        Observer.Expect('verified by the key after', 'false');
        Observer.Verify();
    end;

    local procedure CspSignVerifies(KeyXml: SecretText; var InBlob: Codeunit "Temp Blob"; var SignatureBlob: Codeunit "Temp Blob"): Boolean
    var
        RSACryptoServiceProvider: Codeunit RSACryptoServiceProvider;
        InStr: InStream;
        InStr2: InStream;
    begin
        InBlob.CreateInStream(InStr);
        SignatureBlob.CreateInStream(InStr2);
        exit(RSACryptoServiceProvider.VerifyData(KeyXml, InStr, Enum::"Hash Algorithm"::SHA256, InStr2));
    end;

    [Test]
    procedure CspSign_UnknownChild_ThenValidKey_Length256()
    // CLAIM: RSACryptoServiceProvider.SignData with a valid key, on the codeunit variable whose call with a broken key failed before: no error, and 256 bytes of output.
    var
        Observer: Codeunit "Probe Observer";
        RSACryptoServiceProvider: Codeunit RSACryptoServiceProvider;
        InBlob: Codeunit "Temp Blob";
        OutBlob: Codeunit "Temp Blob";
    begin
        WriteText(InBlob);
        Observer.Observe('accepted', Format(TryCspSign(RSACryptoServiceProvider, KeyOf('UnknownChild'), InBlob, OutBlob), 0, 9));
        CspSign(RSACryptoServiceProvider, KeyOf('Valid'), InBlob, OutBlob);
        Observer.Observe('output length', Format(OutBlob.Length()));
        Observer.Expect('accepted', 'false');
        Observer.Expect('output length', '256');
        Observer.Verify();
    end;
}
