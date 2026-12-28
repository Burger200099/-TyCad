// SPDX-License-Identifier: LGPL-2.1-or-later
{ B14: the integrity check of a parts file. CheckLibraryIntegrity reads the open library (it changes nothing, so a read only library is fine) and lists what is wrong:
  SQLite's own check, foreign keys, orphan ratings, units that are not the quantity's unit, products or parts without a (usable) class, fields and children the class does not
  give, loops in the class / kind / object trees, symbols and links that point into another part, missing validation triggers and views. Each finding is an error (the file is
  inconsistent) or a warning (odd, but nothing breaks). The window that shows the list is Fintegrity.pas.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UPartsIntegrity;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UPartsDb;

type
  TIntegritySeverity = (isWarning, isError);

  TIntegrityIssue = record
    Severity: TIntegritySeverity;
    Area, Item, Problem: String;
  end;
  TIntegrityIssueArray = array of TIntegrityIssue;

{ every problem found in the open library (empty when it is sound) }
function CheckLibraryIntegrity(ALib: TPartsLibrary): TIntegrityIssueArray;
function CountIssues(const Issues: TIntegrityIssueArray; Sev: TIntegritySeverity): Integer;
{ the findings as plain text, one per line, with a header line with the counts }
function IntegrityReportText(const Issues: TIntegrityIssueArray): String;

const
  INTEGRITY_MAX_PER_CHECK = 100;

implementation

uses UStrings;

type
  { collects the findings of one run }
  TChecker = class
    Lib: TPartsLibrary;
    Issues: TIntegrityIssueArray;
    procedure Add(Sev: TIntegritySeverity; const Area, Item, Problem: String);
    { runs a query whose rows are (item, detail); each row becomes a finding whose text is Format(Msg, [detail]); returns the number of rows }
    function Run(Sev: TIntegritySeverity; const Area, Msg, SQL: String): Integer;
  end;

{ ===========================================================================
  TChecker.Add  (procedure)
  =========================================================================== }
procedure TChecker.Add(Sev: TIntegritySeverity; const Area, Item, Problem: String);
var
  N: Integer;
begin
  N := Length(Issues);
  SetLength(Issues, N + 1);
  Issues[N].Severity := Sev;
  Issues[N].Area := Area;
  Issues[N].Item := Item;
  Issues[N].Problem := Problem;
end;

{ ===========================================================================
  TChecker.Run  (function)
  Parameters:
    Sev: TIntegritySeverity - how bad a row is
    Area, Msg: String - the area shown, the problem text (one %s takes the second column)
    SQL: String - the query; ~ stands for a single quote
  Returns:
    Integer - the number of rows the query gave
  Notes:
    At most INTEGRITY_MAX_PER_CHECK rows are listed; a last line says how many more there were. A query that cannot run (a damaged file) is itself reported.
  =========================================================================== }
function TChecker.Run(Sev: TIntegritySeverity; const Area, Msg, SQL: String): Integer;
var
  Rows: TStringRows;
  i: Integer;
  Detail: String;
begin
  Result := 0;
  try
    Rows := Lib.QueryRows(StringReplace(SQL, '~', '''', [rfReplaceAll]));
  except
    on E: Exception do
    begin
      Add(isError, Area, '', Format(rsIntCheckFailed, [E.Message]));
      Exit;
    end;
  end;
  Result := Length(Rows);
  for i := 0 to High(Rows) do
  begin
    if i >= INTEGRITY_MAX_PER_CHECK then
    begin
      Add(Sev, Area, '', Format(rsIntAndMore, [Length(Rows) - INTEGRITY_MAX_PER_CHECK]));
      Break;
    end;
    Detail := '';
    if Length(Rows[i]) > 1 then
      Detail := Rows[i][1];
    Add(Sev, Area, Rows[i][0], Format(Msg, [Detail]));
  end;
end;

{ ===========================================================================
  CycleSql  (function)
  Parameters:
    Table, IdCol, ParentCol, NameCol: String - a tree table
  Returns:
    String - a query for the rows that are their own ancestor (their chain of parents never ends)
  =========================================================================== }
function CycleSql(const Table, IdCol, ParentCol, NameCol: String): String;
begin
  Result := 'WITH RECURSIVE a(id, p, d) AS (SELECT ' + IdCol + ', ' + ParentCol + ', 0 FROM ' + Table +
    ' UNION ALL SELECT a.id, t.' + ParentCol + ', a.d + 1 FROM a JOIN ' + Table + ' t ON t.' + IdCol + ' = a.p WHERE a.d < 1000) ' +
    'SELECT DISTINCT coalesce(t.' + NameCol + ', ''#'' || t.' + IdCol + '), '''' FROM a JOIN ' + Table + ' t ON t.' + IdCol + ' = a.id WHERE a.d >= 1000';
end;

{ ===========================================================================
  CheckLibraryIntegrity  (function)
  Parameters:
    ALib: TPartsLibrary - the open library
  Returns:
    TIntegrityIssueArray - the findings, in the order of the checks
  =========================================================================== }
function CheckLibraryIntegrity(ALib: TPartsLibrary): TIntegrityIssueArray;
var
  C: TChecker;
  Rows: TStringRows;
  i, Loops: Integer;
  Names: array[0..3] of String = ('Rating_unit', 'PartValue_inherit', 'ObjectValue_inherit', 'PartObject_kind');
  Views: array[0..6] of String = ('ClassAncestors', 'KindAncestors', 'ClassFields', 'KindFields', 'ClassKinds', 'ProductFit', 'ProductFitSummary');
  Sound: Boolean;
  PartName, ProdName: String;
begin
  SetLength(Result, 0);
  if ALib = nil then
    Exit;
  C := TChecker.Create;
  try
    C.Lib := ALib;
    PartName := 'coalesce(p.Name, ''#'' || p.PartID)';
    ProdName := '(pr.Manufacturer || '' '' || pr.MPN)';

    { --- the file itself --- }
    Sound := True;
    try
      Rows := ALib.QueryRows('PRAGMA integrity_check');
      if (Length(Rows) > 0) and (Rows[0][0] <> 'ok') then
      begin
        Sound := False;
        for i := 0 to High(Rows) do
        begin
          if i >= 20 then
            Break;
          C.Add(isError, rsIntAreaFile, '', Format(rsIntSqliteReports, [Rows[i][0]]));
        end;
      end;
    except
      on E: Exception do
      begin
        Sound := False;
        C.Add(isError, rsIntAreaFile, '', Format(rsIntCheckFailed, [E.Message]));
      end;
    end;
    C.Run(isError, rsIntAreaFile, rsIntFkMissing, 'SELECT "table" || ~ row ~ || rowid, parent FROM pragma_foreign_key_check');
    if not Sound then
      Exit(C.Issues);
    C.Run(isError, rsIntAreaFile, rsIntFormatInfo, 'SELECT ~FormatInfo~, n FROM (SELECT count(*) n FROM FormatInfo) WHERE n <> 1');
    C.Run(isWarning, rsIntAreaFile, rsIntLibraryInfo, 'SELECT ~LibraryInfo~, n FROM (SELECT count(*) n FROM LibraryInfo) WHERE n <> 1');
    for i := 0 to High(Names) do
      C.Run(isWarning, rsIntAreaFile, rsIntNoTrigger,
        'SELECT ~' + Names[i] + '~, ~~ WHERE NOT EXISTS (SELECT 1 FROM sqlite_master WHERE type = ~trigger~ AND name = ~' + Names[i] + '~)');
    for i := 0 to High(Views) do
      C.Run(isError, rsIntAreaFile, rsIntNoView,
        'SELECT ~' + Views[i] + '~, ~~ WHERE NOT EXISTS (SELECT 1 FROM sqlite_master WHERE type = ~view~ AND name = ~' + Views[i] + '~)');

    { --- trees that loop back on themselves (the class and kind views would never finish, so the checks that use them are skipped) --- }
    Loops := C.Run(isError, rsIntAreaClasses, rsIntLoop, CycleSql('PartClass', 'ClassID', 'ParentID', 'Name'));
    Loops := Loops + C.Run(isError, rsIntAreaClasses, rsIntLoop, CycleSql('ObjectKind', 'KindID', 'ParentID', 'Name'));
    C.Run(isError, rsIntAreaObjects, rsIntLoop, CycleSql('PartObject', 'ObjectID', 'ParentObjectID', 'Name'));

    { --- classes, fields and what the parts hold --- }
    if Loops = 0 then
    begin
      C.Run(isError, rsIntAreaClasses, rsIntDupField,
        'SELECT c.Name, a.Name FROM ClassFields a JOIN ClassFields b ON a.ClassID = b.ClassID AND a.Name = b.Name AND a.FieldID < b.FieldID JOIN PartClass c ON c.ClassID = a.ClassID');
      C.Run(isError, rsIntAreaParts, rsIntFieldNotInherited,
        'SELECT ' + PartName + ', coalesce(f.Name, ~#~ || v.FieldID) FROM PartValue v JOIN Part p ON p.PartID = v.PartID LEFT JOIN FieldDef f ON f.FieldID = v.FieldID ' +
        'WHERE NOT EXISTS (SELECT 1 FROM ClassFields cf WHERE cf.ClassID = p.ClassID AND cf.FieldID = v.FieldID)');
      C.Run(isError, rsIntAreaObjects, rsIntObjFieldNotInherited,
        'SELECT ' + PartName + ' || ~ / ~ || o.Name, coalesce(f.Name, ~#~ || v.FieldID) FROM ObjectValue v JOIN PartObject o ON o.ObjectID = v.ObjectID JOIN Part p ON p.PartID = o.PartID ' +
        'LEFT JOIN KindFieldDef f ON f.FieldID = v.FieldID WHERE NOT EXISTS (SELECT 1 FROM KindFields kf WHERE kf.KindID = o.KindID AND kf.FieldID = v.FieldID)');
      C.Run(isError, rsIntAreaObjects, rsIntKindNotAllowed,
        'SELECT ' + PartName + ', o.Name FROM PartObject o JOIN Part p ON p.PartID = o.PartID ' +
        'WHERE NOT EXISTS (SELECT 1 FROM ClassKinds ck WHERE ck.ClassID = p.ClassID AND ck.KindID = o.KindID)');
      C.Run(isWarning, rsIntAreaParts, rsIntRequiredMissing,
        'SELECT ' + PartName + ', cf.Name FROM Part p JOIN ClassFields cf ON cf.ClassID = p.ClassID WHERE cf.Required = 1 ' +
        'AND NOT EXISTS (SELECT 1 FROM PartValue v WHERE v.PartID = p.PartID AND v.FieldID = cf.FieldID)');
    end;

    { --- parts --- }
    C.Run(isError, rsIntAreaParts, rsIntNoName, 'SELECT ~#~ || PartID, ~~ FROM Part WHERE trim(Name) = ~~');
    C.Run(isError, rsIntAreaParts, rsIntNoClass,
      'SELECT ' + PartName + ', ~~ FROM Part p WHERE NOT EXISTS (SELECT 1 FROM PartClass c WHERE c.ClassID = p.ClassID)');
    C.Run(isError, rsIntAreaParts, rsIntAbstractClass,
      'SELECT ' + PartName + ', c.Name FROM Part p JOIN PartClass c ON c.ClassID = p.ClassID WHERE c.Abstract = 1');
    C.Run(isWarning, rsIntAreaParts, rsIntBadUid,
      'SELECT ' + PartName + ', p.UID FROM Part p WHERE length(p.UID) <> 36 OR p.UID <> lower(p.UID)');
    C.Run(isError, rsIntAreaParts, rsIntDefaultOther,
      'SELECT ' + PartName + ', ~~ FROM Part p JOIN Symbol s ON s.SymbolID = p.BaseDefault WHERE s.PartID <> p.PartID');
    C.Run(isWarning, rsIntAreaParts, rsIntNoSymbol,
      'SELECT ' + PartName + ', ~~ FROM Part p WHERE NOT EXISTS (SELECT 1 FROM Symbol s WHERE s.PartID = p.PartID)');
    C.Run(isWarning, rsIntAreaParts, rsIntNoDefaultSymbol,
      'SELECT ' + PartName + ', ~~ FROM Part p WHERE p.BaseDefault IS NULL AND EXISTS (SELECT 1 FROM Symbol s WHERE s.PartID = p.PartID AND s.Purpose = ~schematic~)');
    C.Run(isError, rsIntAreaParts, rsIntRuleOther,
      'SELECT ' + PartName + ', ~~ FROM PartRule r JOIN Part p ON p.PartID = r.PartID WHERE r.TargetPartID IS NOT NULL AND NOT EXISTS (SELECT 1 FROM Part t WHERE t.PartID = r.TargetPartID)');

    { --- products --- }
    C.Run(isError, rsIntAreaProducts, rsIntNoName, 'SELECT ~#~ || ProductID, ~~ FROM Product WHERE trim(Manufacturer) = ~~ OR trim(MPN) = ~~');
    C.Run(isError, rsIntAreaProducts, rsIntNoClass,
      'SELECT ' + ProdName + ', ~~ FROM Product pr WHERE NOT EXISTS (SELECT 1 FROM PartClass c WHERE c.ClassID = pr.ClassID)');
    C.Run(isError, rsIntAreaProducts, rsIntAbstractClass,
      'SELECT ' + ProdName + ', c.Name FROM Product pr JOIN PartClass c ON c.ClassID = pr.ClassID WHERE c.Abstract = 1');
    C.Run(isWarning, rsIntAreaProducts, rsIntBadUid,
      'SELECT ' + ProdName + ', pr.UID FROM Product pr WHERE length(pr.UID) <> 36 OR pr.UID <> lower(pr.UID)');
    C.Run(isError, rsIntAreaProducts, rsIntReplacedBySelf,
      'SELECT ' + ProdName + ', ~~ FROM Product pr WHERE pr.ReplacedBy = pr.ProductID');
    C.Run(isWarning, rsIntAreaProducts, rsIntSuggestedOtherClass,
      'SELECT ' + PartName + ', ' + ProdName + ' FROM PartProduct pp JOIN Part p ON p.PartID = pp.PartID JOIN Product pr ON pr.ProductID = pp.ProductID WHERE pr.ClassID <> p.ClassID');

    { --- ratings --- }
    C.Run(isError, rsIntAreaRatings, rsIntOrphanRating,
      'SELECT ~Rating ~ || r.RatingID, r.Quantity FROM Rating r WHERE (r.PartID IS NOT NULL AND NOT EXISTS (SELECT 1 FROM Part WHERE PartID = r.PartID)) ' +
      'OR (r.ProductID IS NOT NULL AND NOT EXISTS (SELECT 1 FROM Product WHERE ProductID = r.ProductID)) OR (r.PartID IS NULL AND r.ProductID IS NULL) OR (r.PartID IS NOT NULL AND r.ProductID IS NOT NULL)');
    C.Run(isError, rsIntAreaRatings, rsIntUnknownQuantity,
      'SELECT coalesce(' + PartName + ', ' + ProdName + ', ~#~ || r.RatingID), r.Quantity FROM Rating r LEFT JOIN Part p ON p.PartID = r.PartID LEFT JOIN Product pr ON pr.ProductID = r.ProductID ' +
      'WHERE NOT EXISTS (SELECT 1 FROM RatingQuantity q WHERE q.Name = r.Quantity)');
    C.Run(isError, rsIntAreaRatings, rsIntUnitMismatch,
      'SELECT coalesce(' + PartName + ', ' + ProdName + '), r.Quantity || ~ is ~ || r.Unit || ~, not ~ || q.Unit FROM Rating r JOIN RatingQuantity q ON q.Name = r.Quantity ' +
      'LEFT JOIN Part p ON p.PartID = r.PartID LEFT JOIN Product pr ON pr.ProductID = r.ProductID WHERE r.Unit <> q.Unit');
    C.Run(isError, rsIntAreaRatings, rsIntNoValues,
      'SELECT coalesce(' + PartName + ', ' + ProdName + '), r.Quantity FROM Rating r LEFT JOIN Part p ON p.PartID = r.PartID LEFT JOIN Product pr ON pr.ProductID = r.ProductID ' +
      'WHERE r.Min IS NULL AND r.Typ IS NULL AND r.Max IS NULL');
    C.Run(isError, rsIntAreaRatings, rsIntValueOrder,
      'SELECT coalesce(' + PartName + ', ' + ProdName + '), r.Quantity FROM Rating r LEFT JOIN Part p ON p.PartID = r.PartID LEFT JOIN Product pr ON pr.ProductID = r.ProductID ' +
      'WHERE r.Min > r.Typ OR r.Typ > r.Max OR r.Min > r.Max');
    C.Run(isError, rsIntAreaRatings, rsIntRatingObjectOther,
      'SELECT ' + PartName + ', r.Quantity FROM Rating r JOIN Part p ON p.PartID = r.PartID JOIN PartObject o ON o.ObjectID = r.ObjectID WHERE o.PartID <> r.PartID');
    C.Run(isWarning, rsIntAreaRatings, rsIntAppliesToUnknown,
      'SELECT ' + ProdName + ', r.AppliesTo FROM Rating r JOIN Product pr ON pr.ProductID = r.ProductID WHERE r.AppliesTo IS NOT NULL AND ' +
      '((r.AppliesTo LIKE ~kind:%~ AND NOT EXISTS (SELECT 1 FROM ObjectKind k WHERE k.Name = substr(r.AppliesTo, 6))) OR ' +
      '(r.AppliesTo NOT LIKE ~kind:%~ AND NOT EXISTS (SELECT 1 FROM PartObject o JOIN Part s ON s.PartID = o.PartID WHERE s.ClassID = pr.ClassID AND o.Name = r.AppliesTo)))');

    { --- child objects, symbols, links --- }
    C.Run(isError, rsIntAreaObjects, rsIntParentOther,
      'SELECT ' + PartName + ', o.Name FROM PartObject o JOIN PartObject q ON q.ObjectID = o.ParentObjectID JOIN Part p ON p.PartID = o.PartID WHERE q.PartID <> o.PartID');
    C.Run(isError, rsIntAreaObjects, rsIntDupObjectName,
      'SELECT ' + PartName + ', o.Name FROM PartObject o JOIN Part p ON p.PartID = o.PartID GROUP BY o.PartID, o.Name HAVING count(*) > 1');
    C.Run(isError, rsIntAreaSymbols, rsIntEmptyDrawing,
      'SELECT ' + PartName + ', coalesce(s.Name, ~#~ || s.SymbolID) FROM Symbol s JOIN Part p ON p.PartID = s.PartID WHERE s.Drawing IS NULL OR length(s.Drawing) = 0');
    C.Run(isError, rsIntAreaSymbols, rsIntShowsOther,
      'SELECT ' + PartName + ', coalesce(s.Name, ~#~ || s.SymbolID) FROM Symbol s JOIN Part p ON p.PartID = s.PartID JOIN PartObject o ON o.ObjectID = s.ShowsObject WHERE o.PartID <> s.PartID');
    C.Run(isError, rsIntAreaSymbols, rsIntPinOther,
      'SELECT ' + PartName + ', coalesce(s.Name, ~#~ || s.SymbolID) FROM SymbolPin sp JOIN Symbol s ON s.SymbolID = sp.SymbolID JOIN Part p ON p.PartID = s.PartID ' +
      'JOIN PartObject o ON o.ObjectID = sp.ObjectID WHERE o.PartID <> s.PartID');
    C.Run(isError, rsIntAreaObjects, rsIntLinkOther,
      'SELECT ' + PartName + ', ~~ FROM Link l JOIN Part p ON p.PartID = l.PartID JOIN PartObject a ON a.ObjectID = l.FromObject JOIN PartObject b ON b.ObjectID = l.ToObject ' +
      'WHERE a.PartID <> l.PartID OR b.PartID <> l.PartID');
    Result := C.Issues;
  finally
    C.Free;
  end;
end;

{ ===========================================================================
  CountIssues  (function)
  =========================================================================== }
function CountIssues(const Issues: TIntegrityIssueArray; Sev: TIntegritySeverity): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(Issues) do
    if Issues[i].Severity = Sev then
      Inc(Result);
end;

{ ===========================================================================
  IntegrityReportText  (function)
  =========================================================================== }
function IntegrityReportText(const Issues: TIntegrityIssueArray): String;
var
  i: Integer;
  Sev: String;
begin
  Result := Format(rsIntSummary, [CountIssues(Issues, isError), CountIssues(Issues, isWarning)]);
  for i := 0 to High(Issues) do
  begin
    if Issues[i].Severity = isError then
      Sev := rsIntError
    else
      Sev := rsIntWarning;
    Result := Result + LineEnding + Sev + '|' + Issues[i].Area + '|' + Issues[i].Item + '|' + Issues[i].Problem;
  end;
end;

end.
