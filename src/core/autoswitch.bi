' ---------------------------------------------------------------------------
'  autoswitch.bi - автопереключение.
'
'  Слово проверяется, когда после него нажали пробел. Буфер слова хранит
'  клавиши, поэтому слово можно получить в любой раскладке. Если в
'  раскладке, где его набрали, такого слова нет в словаре, а в другой
'  раскладке есть - слово с пробелом стирается, печатается в той
'  раскладке, и раскладка окна меняется. Break сразу после этого
'  возвращает слово обратно и запоминает его (actions.bi).
'
'  Как у LangBarXX, слово не трогается, если:
'  - его правили Backspace или раскладку сменили посреди слова;
'  - в нём цифры, оно из одних заглавных (аббревиатура) - по настройкам;
'  - оно из одной буквы (по настройке) или начинается с трёх одинаковых
'    знаков;
'  - у одной из раскладок нет словаря.
'  Слово «есть» в раскладке, если его ядро (без знаков по краям) есть в
'  словаре. Если в обеих раскладках слово есть, переключение будет, только
'  когда в другой раскладке у него больше букв: «;er» и «жук» - «er» есть
'  в английском словаре, но «жук» длиннее.
'
'  Раньше пробела - на третьей букве (настройка «с третьей буквы», как
'  «Обработка текста с 3-х символов» LangBarXX): если в раскладке набора
'  нет слов с таким началом (wordstart.bi), а в другой есть, три буквы
'  перепечатываются и раскладка меняется; дальше слово набирается уже в
'  новой раскладке, и проверка на пробеле его пропускает (раскладку
'  сменили посреди слова).

'  Правила переключения (rules.bi) проверяются раньше словаря: «не
'  переключать» оставляет слово как есть, «переключать» меняет раскладку
'  без словаря. На третьей букве действуют только правила «не
'  переключать» с условием «слово целиком» и «начало слова»: если слово
'  ещё может под них подойти, начало не перепечатывается.
'
'  Автоисправление (настройка AutoFix): если слова нет ни в одной
'  раскладке, оно заменяется первым вариантом Hunspell (actions.bi,
'  FixPrepare). Break сразу после этого возвращает слово и запоминает его,
'  Ctrl + Break - следующий вариант.
'
'  Проверка идёт в главном потоке (не в хуке), уже после того как окно
'  получило клавишу; если пользователь успел нажать что-то ещё, слово
'  пропускается.
'
'  Часть LangBarFB (https://github.com/diakin/LangBarFB), лицензия LGPL-3.0
'  (COPYING.LESSER и COPYING в корне репозитория).
' ---------------------------------------------------------------------------

#pragma once

#include once "winapi.bi"
#include once "config.bi"
#include once "layouts.bi"
#include once "sendkeys.bi"
#include once "convert.bi"
#include once "spell.bi"
#include once "actions.bi"
#include once "rules.bi"
#include once "enterguard.bi"

Const AUTOSWITCH_MAX_KEYS = 40
' автоисправление не трогает слова короче (предлоги, сокращения)
Const AUTOFIX_MIN_LETTERS = 3

' Текст клавиш буфера StartIdx..EndIdx в раскладке LayoutIdx; 0 - какая-то
' клавиша символа не даёт (мёртвая клавиша и т. п.)
Private Function AutoWordText(ByVal StartIdx As Long, ByVal EndIdx As Long, ByVal LayoutIdx As Long, _
        TextChars() As UShort) As Long
    Dim LayoutHandle As UInteger = LayoutList(LayoutIdx).LayoutHandle
    ReDim TextChars(0 To EndIdx - StartIdx)
    Dim KeyIdx As Long
    For KeyIdx = StartIdx To EndIdx
        TextChars(KeyIdx - StartIdx) = WordKeyChar(KeyIdx, LayoutHandle)
        If TextChars(KeyIdx - StartIdx) < 32 Then Return 0
    Next
    Return EndIdx - StartIdx + 1
End Function

Private Function AutoHasDigit(TextChars() As UShort, ByVal CharCount As Long) As Long
    Dim CharIdx As Long
    For CharIdx = 0 To CharCount - 1
        If TextChars(CharIdx) >= Asc("0") And TextChars(CharIdx) <= Asc("9") Then Return 1
    Next
    Return 0
End Function

' Все буквы заглавные (и букв больше одной)
Private Function AutoAllCaps(TextChars() As UShort, ByVal CharCount As Long) As Long
    Dim CharIdx As Long, Letters As Long
    For CharIdx = 0 To CharCount - 1
        If LbIsCharAlpha(TextChars(CharIdx)) Then
            If LbIsCharUpper(TextChars(CharIdx)) = 0 Then Return 0
            Letters += 1
        End If
    Next
    Return IIf(Letters > 1, 1, 0)
End Function

' Слово «есть» в раскладке: ядро в словаре. Letters - число букв ядра.
' FoldCase 1 - слово набрано с Caps Lock: проверяется строчными (иначе
' «YT» нашлось бы среди английских сокращений, а «НЕ» не проверялось бы)
Private Function AutoWordKnown(ByVal LayoutIdx As Long, TextChars() As UShort, ByVal CharCount As Long, _
        ByRef Letters As Long, ByRef WordText As String, ByVal FoldCase As Long = 0) As Long
    Dim CoreStart As Long, CoreLength As Long
    Letters = SpellCoreRange(TextChars(), CharCount, CoreStart, CoreLength)
    WordText = SpellAnsiOf(TextChars(), 0, CharCount)
    If Letters = 0 Then Return 0
    If FoldCase = 0 Then Return SpellCheck(LayoutIdx, TextChars(), CoreStart, CoreLength)
    Dim LowChars(0 To CoreLength - 1) As UShort
    Dim CharIdx As Long
    For CharIdx = 0 To CoreLength - 1
        LowChars(CharIdx) = TextChars(CoreStart + CharIdx)
    Next
    LbCharLowerBuff(@LowChars(0), CoreLength)
    Return SpellCheck(LayoutIdx, LowChars(), 0, CoreLength)
End Function

' Слово набрано с включённым Caps Lock: заглавные - от Caps Lock, а не от
' Shift. Для такого слова не действует «не переключать слова заглавными»
' (это для сокращений, набранных с Shift), и словарь проверяется строчными.
Private Function AutoCapsLockWord(ByVal StartIdx As Long, ByVal EndIdx As Long) As Long
    Dim KeyIdx As Long
    For KeyIdx = StartIdx To EndIdx
        If WordKeys(KeyIdx).CapsOn <> 0 Then Return 1
    Next
    Return 0
End Function

' Перепечатывает клавиши буфера WordStart..WordKeyCount-1 (они заняли
' ShownChars символов) текстом TargetChars в раскладке TargetIdx, меняет
' раскладку окна; Break сразу после этого вернёт SourceIdx. IsTypoFix = 1 -
' это исправление опечатки (лишние повторы буквы), а не только раскладки.
Private Sub AutoRetype(ByVal TargetWindow As Any Ptr, ByVal WordStart As Long, ByVal ShownChars As Long, _
        TargetChars() As UShort, ByVal CharCount As Long, ByVal SourceIdx As Long, ByVal TargetIdx As Long, _
        ByRef LogText As String, ByVal IsTypoFix As Long = 0)
    ActionBusy = 1
    ' до нажатий: Enter, нажатый во время перепечатки, тоже задержится
    EnterGuardNote(TargetWindow, IIf(IsTypoFix <> 0, 0, 1))
    Dim TargetHandle As UInteger = LayoutList(TargetIdx).LayoutHandle
    Dim VirtualKeys() As UShort, ShiftFlags() As Long
    Dim KeyCount As Long = WordKeysFor(WordStart, WordStart + CharCount - 1, TargetHandle, VirtualKeys(), ShiftFlags())
    SendKeyTap(LB_VK_BACK, ShownChars)
    ' сначала раскладка, потом нажатия (как Break, actions.bi)
    Dim SwitchResult As Long = LayoutSwitchChecked(TargetWindow, TargetHandle, 30)
    If SwitchResult Then
        SendKeysWithShift(VirtualKeys(), ShiftFlags(), KeyCount)
    Else
        SendUnicodeText(TargetChars(), CharCount)
    End If
    WordCycleActive = 1
    WordCycleStart = WordStart
    WordCycleLayoutIdx = TargetIdx
    WordCycleShownChars = CharCount
    WordCycleUndoIdx = SourceIdx
    RuleNoteAutoSwitch()
    PlayEventSound(SOUND_AUTOSWITCH)
    LogAction(LogText & " -> автопереключение, раскладка: " & SwitchResultText(SwitchResult))
    ActionBusy = 0
End Sub

' Клавиши буфера одинаковые (та же клавиша, тот же Shift)
Private Function AutoSameKey(ByVal FirstIdx As Long, ByVal SecondIdx As Long) As Long
    Return IIf(WordKeys(FirstIdx).VirtualKey = WordKeys(SecondIdx).VirtualKey _
        And WordKeys(FirstIdx).WithShift = WordKeys(SecondIdx).WithShift, 1, 0)
End Function

' В слове WordStart..WordEnd (за ним пробел) три и больше одинаковых
' нажатий подряд - клавиша залипла или нажата лишний раз («ввводить»).
' Если слово с двумя, а потом с одной такой буквой есть в словаре какой-
' нибудь раскладки (сначала - раскладки набора), лишние нажатия убираются
' из буфера, и слово перепечатывается в этой раскладке. Возвращает 1, если
' слово исправлено.
Private Function AutoFixTripled(ByVal TargetWindow As Any Ptr, ByVal WordStart As Long, ByVal WordEnd As Long, _
        ByVal SourceIdx As Long, ByVal FoldCase As Long) As Long
    Dim RunStart As Long = -1, KeyIdx As Long
    For KeyIdx = WordStart To WordEnd - 2
        If AutoSameKey(KeyIdx, KeyIdx + 1) AndAlso AutoSameKey(KeyIdx, KeyIdx + 2) Then
            RunStart = KeyIdx
            Exit For
        End If
    Next
    If RunStart < 0 Then Return 0
    Dim RunLength As Long = 3
    While RunStart + RunLength <= WordEnd AndAlso AutoSameKey(RunStart, RunStart + RunLength)
        RunLength += 1
    Wend
    ' на экране - слово и пробел
    Dim ShownCount As Long = WordEnd - WordStart + 2
    Dim KeepCount As Long, OrderIdx As Long, LayoutIdx As Long, CharIdx As Long
    For KeepCount = 2 To 1 Step -1
        Dim DropCount As Long = RunLength - KeepCount
        Dim CutFrom As Long = RunStart - WordStart + KeepCount
        Dim CutTo As Long = RunStart - WordStart + RunLength
        For OrderIdx = 0 To LayoutCount - 1
            LayoutIdx = (SourceIdx + OrderIdx) Mod LayoutCount
            If SpellDict(LayoutIdx) = 0 Then Continue For
            Dim FullChars() As UShort
            Dim FullCount As Long = AutoWordText(WordStart, WordEnd, LayoutIdx, FullChars())
            If FullCount = 0 Then Continue For
            ' место под слово без лишних букв и пробел после него
            Dim CutChars(0 To FullCount - DropCount) As UShort
            Dim CutCount As Long = 0
            For CharIdx = 0 To FullCount - 1
                If CharIdx >= CutFrom And CharIdx < CutTo Then Continue For
                CutChars(CutCount) = FullChars(CharIdx)
                CutCount += 1
            Next
            Dim CutLetters As Long, CutText As String
            If AutoWordKnown(LayoutIdx, CutChars(), CutCount, CutLetters, CutText, FoldCase) = 0 Then Continue For
            For KeyIdx = RunStart + KeepCount To WordKeyCount - 1 - DropCount
                WordKeys(KeyIdx) = WordKeys(KeyIdx + DropCount)
            Next
            WordKeyCount -= DropCount
            CutChars(CutCount) = 32
            AutoRetype(TargetWindow, WordStart, ShownCount, CutChars(), CutCount + 1, SourceIdx, LayoutIdx, _
                "слово «" & SpellAnsiOf(FullChars(), 0, FullCount) & "»: лишние повторы буквы - «" & CutText & "» " _
                & LayoutList(LayoutIdx).LocaleCode & " есть", 1)
            Return 1
        Next
    Next
    Return 0
End Function

' Готовит исправление опечатки слова TextChars (за ним пробел) по словарю
' раскладки LayoutIdx. Буфер клавиш не нужен: после первого удачного
' вызова он уже сброшен (FixPrepareOriginal). 1 - варианты есть.
Private Function AutoFixPrepareIn(ByVal TargetWindow As Any Ptr, ByVal LayoutIdx As Long, _
        TextChars() As UShort, ByVal CharCount As Long) As Long
    If HunspellSuggest = 0 Or CharCount <= 0 Then Return 0
    ReDim FixOriginal(0 To CharCount - 1)
    Dim CharIdx As Long
    For CharIdx = 0 To CharCount - 1
        FixOriginal(CharIdx) = TextChars(CharIdx)
    Next
    FixOriginalCount = CharCount
    Return FixPrepareOriginal(TargetWindow, LayoutList(LayoutIdx).LayoutHandle, 1, CharCount + 1, 0)
End Function

' Ставит первый вариант подготовленного исправления. Если словарь
' исправления - не раскладки набора, окно переключается в его раскладку,
' а Break вернёт набранное слово SourceChars и раскладку SourceIdx.
Private Sub AutoFixApply(ByVal TargetWindow As Any Ptr, ByVal SourceIdx As Long, _
        SourceChars() As UShort, ByVal CharCount As Long)
    Dim FixIdx As Long = FixLayoutIdx
    EnterGuardNote(TargetWindow, 0)
    If FixConfident = 0 Then LogAction("автоисправление: первый вариант не очевиден, но ставится (FixAlways)")
    FixAuto = 1
    FixShow(0)
    If FixIdx = SourceIdx Then Exit Sub
    FixUndoLayoutIdx = SourceIdx
    ReDim FixUndoChars(0 To CharCount - 1)
    Dim CharIdx As Long
    For CharIdx = 0 To CharCount - 1
        FixUndoChars(CharIdx) = SourceChars(CharIdx)
    Next
    FixUndoCount = CharCount
    Dim SwitchResult As Long = LayoutSwitchChecked(TargetWindow, LayoutList(FixIdx).LayoutHandle, 30)
    LogAction("автоисправление в раскладке " & LayoutList(FixIdx).LocaleCode & ", раскладка: " _
        & SwitchResultText(SwitchResult))
End Sub

' Исправление опечатки слова WordStart..WordEnd, которого нет ни в одной
' раскладке. Сначала варианты по словарю раскладки набора; если их нет
' или первый не очевиден - слово переводится в другие раскладки, и
' варианты ищутся там. Очевидный вариант ставится сразу; иначе (при
' FixAlways) - вариант с меньшей ценой, при равной - раскладки набора.
' Исправление в другой раскладке переключает раскладку окна. 1 - слово
' исправлено.
Private Function AutoFixAnyLayout(ByVal TargetWindow As Any Ptr, ByVal WordStart As Long, ByVal WordEnd As Long, _
        ByVal SourceIdx As Long, SourceChars() As UShort, ByVal CharCount As Long, ByVal CapsLockWord As Long) As Long
    ' слово во всех раскладках - заранее: после первой подготовки
    ' исправления буфер клавиш сброшен
    Dim FormChars(0 To MAX_LAYOUTS - 1, 0 To CharCount - 1) As UShort
    Dim FormReady(0 To MAX_LAYOUTS - 1) As Long
    Dim LayoutIdx As Long, CharIdx As Long, OrderIdx As Long
    For LayoutIdx = 0 To LayoutCount - 1
        If LayoutIdx = SourceIdx Or SpellDict(LayoutIdx) = 0 Then Continue For
        Dim AltChars() As UShort
        If AutoWordText(WordStart, WordEnd, LayoutIdx, AltChars()) = 0 Then Continue For
        If Settings.AutoIgnoreCaps AndAlso CapsLockWord = 0 AndAlso AutoAllCaps(AltChars(), CharCount) Then Continue For
        Dim AltLetters As Long = 0
        For CharIdx = 0 To CharCount - 1
            FormChars(LayoutIdx, CharIdx) = AltChars(CharIdx)
            If LbIsCharAlpha(AltChars(CharIdx)) Then AltLetters += 1
        Next
        If AltLetters >= AUTOFIX_MIN_LETTERS Then FormReady(LayoutIdx) = 1
    Next

    ' раскладка набора
    Dim BestIdx As Long = -1, BestScore As Long
    If AutoFixPrepareIn(TargetWindow, SourceIdx, SourceChars(), CharCount) Then
        If FixConfident Then
            AutoFixApply(TargetWindow, SourceIdx, SourceChars(), CharCount)
            Return 1
        End If
        BestIdx = SourceIdx
        BestScore = FixScores(0)
    End If

    ' другие раскладки
    Dim TryChars(0 To CharCount - 1) As UShort
    For OrderIdx = 1 To LayoutCount - 1
        LayoutIdx = (SourceIdx + OrderIdx) Mod LayoutCount
        If FormReady(LayoutIdx) = 0 Then Continue For
        For CharIdx = 0 To CharCount - 1
            TryChars(CharIdx) = FormChars(LayoutIdx, CharIdx)
        Next
        If AutoFixPrepareIn(TargetWindow, LayoutIdx, TryChars(), CharCount) = 0 Then Continue For
        LogAction("автоисправление: «" & SpellAnsiOf(TryChars(), 0, CharCount) & "» " _
            & LayoutList(LayoutIdx).LocaleCode & " - первый вариант «" _
            & SpellAnsiOf(FixChars(), FixStarts(0), FixLengths(0)) & "»" & IIf(FixConfident, "", " (не очевиден)"))
        If FixConfident Then
            AutoFixApply(TargetWindow, SourceIdx, SourceChars(), CharCount)
            Return 1
        End If
        If BestIdx < 0 OrElse FixScores(0) < BestScore Then
            BestIdx = LayoutIdx
            BestScore = FixScores(0)
        End If
    Next
    If BestIdx < 0 Then Return 0

    ' очевидного нет - лучший вариант заново (подготовлено последнее)
    If BestIdx = SourceIdx Then
        AutoFixPrepareIn(TargetWindow, SourceIdx, SourceChars(), CharCount)
    Else
        For CharIdx = 0 To CharCount - 1
            TryChars(CharIdx) = FormChars(BestIdx, CharIdx)
        Next
        AutoFixPrepareIn(TargetWindow, BestIdx, TryChars(), CharCount)
    End If
    ' FixAlways (по умолчанию) - первый вариант лучше слова, которого нет
    ' в словаре; Break вернёт набранное
    If Settings.AutoFixAlways <> 0 Then
        AutoFixApply(TargetWindow, SourceIdx, SourceChars(), CharCount)
        Return 1
    End If
    ' слово остаётся, Ctrl + Break сразу после этого покажет варианты
    FixSerial = WordChangeSerial
    LogAction("автоисправление: слово не тронуто")
    Return 0
End Function

' Правила переключения для клавиш WordStart..WordEnd, набранных в
' раскладке SourceIdx: 0 - ни одно не подошло, RULE_KEEP + 1 - не
' переключать, RULE_SWITCH + 1 - переключать в TargetIdx. Сочетание
' сравнивается со словом (без знаков по краям) в каждой раскладке, сначала
' в раскладке набора; действует первое подошедшее правило.
Private Function AutoRuleDecide(ByVal WordStart As Long, ByVal WordEnd As Long, ByVal SourceIdx As Long, _
        ByRef TargetIdx As Long, ByRef RuleInfo As String) As Long
    If Settings.RuleCount = 0 Then Return 0
    Dim FormText(0 To MAX_LAYOUTS - 1) As String, FormLower(0 To MAX_LAYOUTS - 1) As String
    Dim LayoutIdx As Long
    For LayoutIdx = 0 To LayoutCount - 1
        Dim LayoutChars() As UShort
        Dim CharCount As Long = AutoWordText(WordStart, WordEnd, LayoutIdx, LayoutChars())
        If CharCount = 0 Then Continue For
        Dim CoreStart As Long, CoreLength As Long
        If SpellCoreRange(LayoutChars(), CharCount, CoreStart, CoreLength) = 0 Then Continue For
        FormText(LayoutIdx) = SpellAnsiOf(LayoutChars(), CoreStart, CoreLength)
        FormLower(LayoutIdx) = RuleLower(FormText(LayoutIdx))
    Next
    Dim RuleIdx As Long, OrderIdx As Long
    For RuleIdx = 0 To Settings.RuleCount - 1
        For OrderIdx = 0 To LayoutCount - 1
            LayoutIdx = (SourceIdx + OrderIdx) Mod LayoutCount
            If FormText(LayoutIdx) = "" Then Continue For
            If RuleMatches(Settings.Rule(RuleIdx), FormText(LayoutIdx), FormLower(LayoutIdx)) = 0 Then Continue For
            RuleInfo = "правило " & RuleDescribe(Settings.Rule(RuleIdx))
            If Settings.Rule(RuleIdx).Action = RULE_KEEP Then Return RULE_KEEP + 1
            ' совпало в раскладке набора - следующая раскладка
            TargetIdx = IIf(LayoutIdx = SourceIdx, (SourceIdx + 1) Mod LayoutCount, LayoutIdx)
            Return RULE_SWITCH + 1
        Next
    Next
    Return 0
End Function

' Три клавиши WordStart.. могут оказаться началом слова из правила «не
' переключать» (слово целиком или начало слова) в какой-то раскладке
Private Function AutoRuleKeepsStart(ByVal WordStart As Long, ByRef RuleInfo As String) As Long
    If Settings.RuleCount = 0 Then Return 0
    Dim RuleIdx As Long, LayoutIdx As Long
    For LayoutIdx = 0 To LayoutCount - 1
        Dim LayoutChars() As UShort
        If AutoWordText(WordStart, WordStart + 2, LayoutIdx, LayoutChars()) = 0 Then Continue For
        Dim PrefixText As String = SpellAnsiOf(LayoutChars(), 0, 3)
        Dim PrefixLower As String = RuleLower(PrefixText)
        For RuleIdx = 0 To Settings.RuleCount - 1
            If Settings.Rule(RuleIdx).Action <> RULE_KEEP Then Continue For
            If RuleMayMatchStart(Settings.Rule(RuleIdx), PrefixText, PrefixLower) Then
                RuleInfo = "правило " & RuleDescribe(Settings.Rule(RuleIdx))
                Return 1
            End If
        Next
    Next
    Return 0
End Function

Declare Function AutoReadWordStart(ByVal SpaceIdx As Long, ByVal SourceHandle As UInteger, _
    ByVal CheckRight As Long = 0) As Long
Declare Sub AutoSwitchStartCheck()

' Клавиша слова попала в буфер: если в слове ровно три клавиши - проверка
' начала слова по таблицам начал (нажатия, задержанные при чтении текста
' перед словом, посылаются после проверки)
Sub AutoSwitchStart()
    AutoSwitchStartCheck()
    If KbHoldActive Then SendHeldKeys()
End Sub

Sub AutoSwitchStartCheck()
    If Settings.AutoSwitch = 0 Or Settings.AutoEarly = 0 Or SpellDictCount = 0 Or LayoutCount < 2 Then Exit Sub
    If ActionBusy Or WordKeyCount < 3 Then Exit Sub
    Dim WordStart As Long = WordKeyCount - 3
    ' ровно три клавиши после пробела или начала буфера
    Dim KeyIdx As Long
    For KeyIdx = WordStart To WordKeyCount - 1
        If WordKeys(KeyIdx).VirtualKey = LB_VK_SPACE Then Exit Sub
    Next
    If WordStart > 0 AndAlso WordKeys(WordStart - 1).VirtualKey <> LB_VK_SPACE Then Exit Sub
    Dim SourceHandle As UInteger = WordKeys(WordStart).LayoutHandle
    For KeyIdx = WordStart To WordKeyCount - 1
        If WordKeys(KeyIdx).LayoutHandle <> SourceHandle Or WordKeys(KeyIdx).AfterBackspace Then Exit Sub
    Next
    ' набрано после перемещения каретки (начало строки, щелчок, стрелки) -
    ' может быть продолжением слова: текст перед ним берётся из окна. Если
    ' перед ним пробел или начало строки - это начало слова; если буквы -
    ' слово проверится после пробела
    If WordStart = 0 And WordInsideText <> 0 Then
        If AutoReadWordStart(3, SourceHandle, 1) = 0 Then Exit Sub
        If WordKeyCount <> 3 Then Exit Sub
    End If
    Dim TargetWindow As Any Ptr = WordWindow
    If LayoutOfWindow(TargetWindow).LayoutHandle <> SourceHandle Then Exit Sub
    Dim SourceIdx As Long = LayoutIndexOf(SourceHandle)
    If SourceIdx < 0 Then Exit Sub
    Dim SourceChars() As UShort
    If AutoWordText(WordStart, WordKeyCount - 1, SourceIdx, SourceChars()) = 0 Then Exit Sub
    If SourceChars(0) = SourceChars(1) AndAlso SourceChars(1) = SourceChars(2) Then Exit Sub
    If Settings.AutoIgnoreDigits AndAlso AutoHasDigit(SourceChars(), 3) Then Exit Sub
    Dim RuleInfo As String
    If AutoRuleKeepsStart(WordStart, RuleInfo) Then
        LogAction("начало «" & SpellAnsiOf(SourceChars(), 0, 3) & "»: " & RuleInfo & " - проверка после пробела")
        Exit Sub
    End If
    ' начало из букв, которое есть в языке раскладки, - всё в порядке
    Dim SourceLetters As Long = 1
    Dim CharIdx As Long
    For CharIdx = 0 To 2
        If LbIsCharAlpha(SourceChars(CharIdx)) = 0 Then SourceLetters = 0
    Next
    Dim SourceKnown As Long = 0
    If SourceLetters Then
        SourceKnown = StartKnown(SourceIdx, SourceChars(), 0)
        ' таблицы нет - решать не по чему
        If SourceKnown < 0 Then Exit Sub
    End If
    Dim LogText As String = "начало «" & SpellAnsiOf(SourceChars(), 0, 3) & "» " & LayoutList(SourceIdx).LocaleCode _
        & IIf(SourceKnown, " есть", " нет")
    If SourceKnown Then
        LogAction(LogText)
        Exit Sub
    End If

    Dim AltIdx As Long
    For AltIdx = 0 To LayoutCount - 1
        If AltIdx = SourceIdx Then Continue For
        Dim AltChars() As UShort
        If AutoWordText(WordStart, WordKeyCount - 1, AltIdx, AltChars()) = 0 Then Continue For
        Dim AltLetters As Long = 1
        For CharIdx = 0 To 2
            If LbIsCharAlpha(AltChars(CharIdx)) = 0 Then AltLetters = 0
        Next
        If AltLetters = 0 Then Continue For
        If Settings.AutoIgnoreCaps AndAlso AutoAllCaps(AltChars(), 3) _
                AndAlso AutoCapsLockWord(WordStart, WordKeyCount - 1) = 0 Then Continue For
        Dim AltKnown As Long = StartKnown(AltIdx, AltChars(), 0)
        LogText &= "; «" & SpellAnsiOf(AltChars(), 0, 3) & "» " & LayoutList(AltIdx).LocaleCode _
            & IIf(AltKnown > 0, " есть", " нет")
        If AltKnown > 0 Then
            AutoRetype(TargetWindow, WordStart, 3, AltChars(), 3, SourceIdx, AltIdx, LogText)
            Exit Sub
        End If
    Next
    LogAction(LogText)
End Sub

' Слово перед пробелом SpaceIdx начато после перемещения каретки: в
' буфере может быть только его конец. Выделяет назад до начала слова
' (Ctrl+Shift+Left), копирует, снимает выделение (Right - каретка снова
' после пробела) и дописывает в начало буфера клавиши недостающего начала
' (раскладка - как у слова в буфере). Нажатия пользователя в это время
' задерживаются (kbhook.bi); послать их потом - AutoSwitchWord.
' CheckRight (проверка третьей буквы): сначала Right, и в копию попадает
' знак после каретки; если это буква, набранное - начало или середина
' слова, которое уже было в окне («фтп» перед «тп» в поле с именем файла),
' и ранняя проверка не нужна. Каретка возвращается на место (Right, Left).
' Возвращает 1, если в буфере теперь всё слово.
' Сначала проверяется, отдаёт ли окно выделенный текст: Shift+Left,
' Ctrl+C, Shift+Right (слева от каретки - набранная буква, поэтому
' выделять есть что; Shift+Right возвращает каретку и там, где Shift не
' действует). Если не отдаёт (поле игры Walker, класс WALKER), чтения нет:
' раньше Right и выделение Ctrl+Shift+Left оставались, и следующая буква
' заменяла выделенное начало слова (журнал 2026-12-04). Окно, которое
' не отдало текст два раза подряд, запоминается (AutoNoCopyWindow), и в
' нём чтение больше не пробуется: каждая проба ждёт копию полсекунды.
' Окно может отвечать на Ctrl+C позже, чем через полсекунду: тогда копия
' от прежней пробы приходит во время следующей и читается как её. Поэтому
' пробная копия должна быть ровно знаком слева от каретки (последняя
' набранная буква или пробел), а копия после Ctrl+Shift+Left - кончаться
' набранным; иначе выделение снимается Right, и слово не проверяется
' (журнал 2026-12-06: пробная копия «к» пришла на секунду позже, копия
' слова - один знак, Shift+Right один раз оставил выделенным «Тск», и
' следующие буквы заменили его).
Const AUTOREAD_MAX_STEPS = 200
Const AUTOREAD_NOCOPY_LIMIT = 2
Dim Shared AutoNoCopyWindow As Any Ptr
Dim Shared AutoNoCopyCount As Long

' Копия кончается набранным: после него только пробелы и переводы строк,
' а при ExtraAllowed (Right перед выделением) - ещё один любой знак
Function AutoCopyEndsWithTyped(TextChars() As UShort, ByVal CharCount As Long, _
        TypedChars() As UShort, ByVal TypedCount As Long, ByVal ExtraAllowed As Long) As Long
    Dim TextEnd As Long = CharCount
    While TextEnd > 0 AndAlso TextChars(TextEnd - 1) <= 32
        TextEnd -= 1
    Wend
    Dim TryIdx As Long, CharIdx As Long
    For TryIdx = 0 To IIf(ExtraAllowed, 1, 0)
        Dim EndPos As Long = IIf(TryIdx = 0, TextEnd, CharCount - 1)
        If EndPos - TypedCount < 0 Then Continue For
        Dim Matches As Long = 1
        For CharIdx = 0 To TypedCount - 1
            If TextChars(EndPos - TypedCount + CharIdx) <> TypedChars(CharIdx) Then
                Matches = 0
                Exit For
            End If
        Next
        If Matches Then Return 1
    Next
    Return 0
End Function
Function AutoReadWordStart(ByVal SpaceIdx As Long, ByVal SourceHandle As UInteger, _
        ByVal CheckRight As Long = 0) As Long
    Dim TypedCount As Long = SpaceIdx
    Dim TypedChars(0 To TypedCount - 1) As UShort
    Dim KeyIdx As Long, CharIdx As Long
    For KeyIdx = 0 To TypedCount - 1
        TypedChars(KeyIdx) = WordKeyChar(KeyIdx, SourceHandle)
    Next
    If WordWindow <> 0 AndAlso WordWindow = AutoNoCopyWindow AndAlso AutoNoCopyCount >= AUTOREAD_NOCOPY_LIMIT Then
        LogAction("автопереключение: слово начато после перемещения каретки, окно не отдаёт выделенный текст - не проверяется")
        Return 0
    End If
    ActionBusy = 1
    KbHoldStart()
    Dim TextChars() As UShort
    SendKeyWithModifier(LB_VK_SHIFT, LB_VK_LEFT)
    SendWaitPump(20)
    Dim ProbeCount As Long = CopySelectionText(TextChars())
    SendKeyWithModifier(LB_VK_SHIFT, LB_VK_RIGHT)
    ' знак слева от каретки: пробел (проверка после пробела) или последняя буква
    Dim ExpectedChar As UShort
    If WordKeyCount > TypedCount Then
        ExpectedChar = WordKeyChar(TypedCount, SourceHandle)
    Else
        ExpectedChar = TypedChars(TypedCount - 1)
    End If
    Dim ProbeText As String
    If ProbeCount > 0 Then
        ProbeText = SpellAnsiOf(TextChars(), 0, IIf(ProbeCount > 10, 10, ProbeCount))
        If ProbeCount <> 1 OrElse (TextChars(0) <> ExpectedChar _
                AndAlso (ExpectedChar > 32 OrElse TextChars(0) > 32)) Then
            LogAction("автопереключение: пробная копия «" & ProbeText & "» - не знак слева от каретки (окно копирует с задержкой?)")
            ProbeCount = 0
        End If
    End If
    If ProbeCount <= 0 Then
        ActionBusy = 0
        If WordWindow <> AutoNoCopyWindow Then
            AutoNoCopyWindow = WordWindow
            AutoNoCopyCount = 0
        End If
        AutoNoCopyCount += 1
        LogAction("автопереключение: слово начато после перемещения каретки, окно не отдаёт выделенный текст (Ctrl+C) - не проверяется" _
            & IIf(AutoNoCopyCount >= AUTOREAD_NOCOPY_LIMIT, ", в этом окне больше не пробуется", ""))
        Return 0
    End If
    If WordWindow = AutoNoCopyWindow Then AutoNoCopyCount = 0
    If CheckRight Then SendKeyTap(LB_VK_RIGHT)
    SendKeyWithModifiers(LB_VK_CONTROL, LB_VK_SHIFT, LB_VK_LEFT)
    SendWaitPump(20)
    Dim CharCount As Long = CopySelectionText(TextChars())
    If CharCount > 0 AndAlso AutoCopyEndsWithTyped(TextChars(), CharCount, TypedChars(), TypedCount, CheckRight) = 0 Then
        ' копия не та (пришла от прежнего Ctrl+C): длина выделения неизвестна
        SendKeyTap(LB_VK_RIGHT)
        If CheckRight Then SendKeyTap(LB_VK_LEFT)
        ActionBusy = 0
        LogAction("автопереключение: слово начато после перемещения каретки, копия «" _
            & SpellAnsiOf(TextChars(), IIf(CharCount > 20, CharCount - 20, 0), IIf(CharCount > 20, 20, CharCount)) _
            & "» не кончается набранным «" & SpellAnsiOf(TypedChars(), 0, TypedCount) & "» - не проверяется")
        Return 0
    End If
    ' выделение снимается Shift+Right столько раз, сколько в нём позиций
    ' каретки (CR LF - одна): каретка - снова там, где была. Просто Right
    ' не годится: поле с именем файла в окне сохранения (IrfanView) ставит
    ' каретку не в конец выделения, а на знак правее его начала, и набор
    ' продолжался внутри слова. Выделение есть, только если скопировалось.
    If CharCount > 0 Then
        Dim CaretSteps As Long = CharCount
        For CharIdx = 1 To CharCount - 1
            If TextChars(CharIdx - 1) = 13 AndAlso TextChars(CharIdx) = 10 Then CaretSteps -= 1
        Next
        If CaretSteps <= AUTOREAD_MAX_STEPS Then
            SendKeyWithModifier(LB_VK_SHIFT, LB_VK_RIGHT, CaretSteps)
        Else
            SendKeyTap(LB_VK_RIGHT)
        End If
    Else
        ' пробная копия прошла, а эта нет: выделение, скорее всего, есть -
        ' Right снимает его (каретка в конце выделения), Left отменяет
        ' Right перед выделением
        SendKeyTap(LB_VK_RIGHT)
        If CheckRight Then SendKeyTap(LB_VK_LEFT)
    End If
    Dim RightIsLetter As Long = 0
    If CheckRight AndAlso CharCount > 0 Then
        ' копия кончается набранным - каретка была в конце текста, Right её
        ' не сдвинул; иначе последний знак копии - знак после каретки
        Dim AtTextEnd As Long = IIf(CharCount >= TypedCount, 1, 0)
        For CharIdx = 0 To TypedCount - 1
            If AtTextEnd = 0 Then Exit For
            If TextChars(CharCount - TypedCount + CharIdx) <> TypedChars(CharIdx) Then AtTextEnd = 0
        Next
        If AtTextEnd = 0 Then
            SendKeyTap(LB_VK_LEFT)
            If TextChars(CharCount - 1) > 32 Then RightIsLetter = 1
            CharCount -= 1
        End If
    End If
    ActionBusy = 0
    If RightIsLetter Then
        LogAction("автопереключение: справа от набранного «" & SpellAnsiOf(TypedChars(), 0, TypedCount) _
            & "» в окне знак «" & SpellAnsiOf(TextChars(), CharCount, 1) & "» - слово продолжается, проверка после пробела")
        Return 0
    End If
    If CharCount <= 0 Then
        LogAction("автопереключение: слово начато после перемещения каретки, начало слова не скопировалось - не проверяется")
        Return 0
    End If
    ' скопировано «начало + набранное + пробелы»
    Dim TextEnd As Long = CharCount
    While TextEnd > 0 AndAlso TextChars(TextEnd - 1) <= 32
        TextEnd -= 1
    Wend
    Dim PrefixEnd As Long = TextEnd - TypedCount
    Dim Matches As Long = IIf(PrefixEnd >= 0, 1, 0)
    For CharIdx = 0 To TypedCount - 1
        If Matches = 0 Then Exit For
        If TextChars(PrefixEnd + CharIdx) <> TypedChars(CharIdx) Then Matches = 0
    Next
    If Matches = 0 Then
        LogAction("автопереключение: слово начато после перемещения каретки, скопированный текст не кончается набранным - не проверяется")
        Return 0
    End If
    ' начало - после последнего пробела или перевода строки
    Dim PrefixStart As Long = PrefixEnd
    While PrefixStart > 0 AndAlso TextChars(PrefixStart - 1) > 32
        PrefixStart -= 1
    Wend
    Dim PrefixCount As Long = PrefixEnd - PrefixStart
    WordInsideText = 0
    If PrefixCount = 0 Then
        LogAction("автопереключение: слово начато после перемещения каретки - перед ним пробел, проверяется как обычно")
        Return 1
    End If
    If WordKeyCount + PrefixCount > WORD_BUFFER_SIZE Or TypedCount + PrefixCount > AUTOSWITCH_MAX_KEYS Then Return 0
    ' клавиши начала в раскладке слова; знак не из неё - слово из двух раскладок
    Dim PrefixKeys(0 To PrefixCount - 1) As TypedKey
    For CharIdx = 0 To PrefixCount - 1
        Dim KeyInfo As Short = LbVkKeyScanEx(TextChars(PrefixStart + CharIdx), Cast(Any Ptr, SourceHandle))
        ' -1 - нет клавиши; биты Ctrl и Alt (AltGr) - так не набрать
        If KeyInfo = -1 OrElse (KeyInfo And &h600) <> 0 Then
            LogAction("автопереключение: начало слова «" & SpellAnsiOf(TextChars(), PrefixStart, PrefixCount) _
                & "» не набирается в раскладке слова - не проверяется")
            Return 0
        End If
        With PrefixKeys(CharIdx)
            .VirtualKey = KeyInfo And &hFF
            .WithShift = IIf((KeyInfo And &h100) <> 0, 1, 0)
            .CapsOn = 0
            .LayoutHandle = SourceHandle
            .AfterBackspace = 0
        End With
    Next
    For KeyIdx = WordKeyCount - 1 To 0 Step -1
        WordKeys(KeyIdx + PrefixCount) = WordKeys(KeyIdx)
    Next
    For CharIdx = 0 To PrefixCount - 1
        WordKeys(CharIdx) = PrefixKeys(CharIdx)
    Next
    WordKeyCount += PrefixCount
    LogAction("автопереключение: слово начато после перемещения каретки - начало «" _
        & SpellAnsiOf(TextChars(), PrefixStart, PrefixCount) & "» взято из окна")
    Return 1
End Function

Declare Sub AutoSwitchWordCheck()

' Пробел попал в буфер слова: проверить слово перед ним (нажатия,
' задержанные при чтении начала слова, посылаются после проверки: иначе
' автопереключение стёрло бы их вместо слова)
Sub AutoSwitchWord()
    AutoSwitchWordCheck()
    If KbHoldActive Then SendHeldKeys()
End Sub

Sub AutoSwitchWordCheck()
    If ActionBusy Then
        ' идёт другое действие или ждём смены раскладки - проверить потом
        If Settings.AutoSwitch <> 0 Or FixLearnCount > 0 Then WordSpaceFed = 1
        Exit Sub
    End If
    ' слово, исправленное вручную после исправления опечатки, - в словарь
    ' (actions.bi); работает и без автопереключения (Ctrl + Break)
    FixLearnOnSpace()
    If Settings.AutoSwitch = 0 Or LayoutCount < 2 Then Exit Sub
    If SpellDictCount = 0 And Settings.RuleCount = 0 Then Exit Sub
    ' последний в буфере - пробел, перед ним - не пробел
    If WordKeyCount < 2 Then Exit Sub
    Dim SpaceIdx As Long = WordKeyCount - 1
    If WordKeys(SpaceIdx).VirtualKey <> LB_VK_SPACE Then Exit Sub
    If WordKeys(SpaceIdx - 1).VirtualKey = LB_VK_SPACE Then Exit Sub
    Dim WordStart As Long = WordStartBefore(SpaceIdx)
    If WordStart < 0 Then Exit Sub
    Dim WordEnd As Long = SpaceIdx - 1
    If WordEnd - WordStart + 1 > AUTOSWITCH_MAX_KEYS Then Exit Sub
    If WordStart = 0 And WordInsideText <> 0 Then
        ' только что набранное может быть концом слова, которое уже было в окне
        If SpaceIdx <> WordKeyCount - 1 OrElse AutoReadWordStart(SpaceIdx, WordKeys(0).LayoutHandle) = 0 Then Exit Sub
        SpaceIdx = WordKeyCount - 1
        WordEnd = SpaceIdx - 1
        If WordEnd - WordStart + 1 > AUTOSWITCH_MAX_KEYS Then Exit Sub
    End If

    ' набрано в одной раскладке, без правки, и окно всё ещё в ней
    Dim SourceHandle As UInteger = WordKeys(WordStart).LayoutHandle
    Dim KeyIdx As Long
    For KeyIdx = WordStart To SpaceIdx
        If WordKeys(KeyIdx).LayoutHandle <> SourceHandle Then Exit Sub
        If WordKeys(KeyIdx).AfterBackspace Then
            LogAction("автопереключение: слово правили Backspace - не проверяется")
            Exit Sub
        End If
    Next
    Dim TargetWindow As Any Ptr = WordWindow
    If LayoutOfWindow(TargetWindow).LayoutHandle <> SourceHandle Then Exit Sub
    Dim SourceIdx As Long = LayoutIndexOf(SourceHandle)
    If SourceIdx < 0 Then Exit Sub

    Dim SourceChars() As UShort
    Dim CharCount As Long = AutoWordText(WordStart, WordEnd, SourceIdx, SourceChars())
    If CharCount = 0 Then Exit Sub
    ' три одинаковых знака в начале - не слово
    ' (три одинаковые буквы - не выход: может быть залипшая клавиша, AutoFixTripled)
    If CharCount >= 3 AndAlso SourceChars(0) = SourceChars(1) AndAlso SourceChars(1) = SourceChars(2) _
            AndAlso LbIsCharAlpha(SourceChars(0)) = 0 Then Exit Sub

    ' правила - раньше словаря и настроек «не переключать слова с цифрами...»
    Dim RuleTarget As Long = -1, RuleInfo As String
    Dim RuleResult As Long = AutoRuleDecide(WordStart, WordEnd, SourceIdx, RuleTarget, RuleInfo)
    If RuleResult = RULE_KEEP + 1 Then
        LogAction("слово «" & SpellAnsiOf(SourceChars(), 0, CharCount) & "»: " & RuleInfo & " - не переключается")
        Exit Sub
    End If
    If RuleResult = RULE_SWITCH + 1 Then
        Dim RuleChars() As UShort
        If AutoWordText(WordStart, WordEnd, RuleTarget, RuleChars()) > 0 Then
            ReDim Preserve RuleChars(0 To CharCount)
            RuleChars(CharCount) = 32
            AutoRetype(TargetWindow, WordStart, CharCount + 1, RuleChars(), CharCount + 1, SourceIdx, RuleTarget, _
                "слово «" & SpellAnsiOf(SourceChars(), 0, CharCount) & "»: " & RuleInfo)
            If WordSpaceFed Then
                WordSpaceFed = 0
                AutoSwitchWord()
            End If
            Exit Sub
        End If
    End If

    If SpellDict(SourceIdx) = 0 Then Exit Sub
    If Settings.AutoIgnoreDigits AndAlso AutoHasDigit(SourceChars(), CharCount) Then Exit Sub

    Dim CapsLockWord As Long = AutoCapsLockWord(WordStart, WordEnd)
    Dim SourceLetters As Long, SourceText As String
    Dim SourceKnown As Long = AutoWordKnown(SourceIdx, SourceChars(), CharCount, SourceLetters, SourceText, CapsLockWord)
    Dim LogText As String = "слово «" & SourceText & "» " & LayoutList(SourceIdx).LocaleCode _
        & IIf(SourceKnown, " есть", " нет")

    Dim TargetIdx As Long = -1
    Dim TargetChars() As UShort
    Dim AltIdx As Long
    For AltIdx = 0 To LayoutCount - 1
        If AltIdx = SourceIdx Or SpellDict(AltIdx) = 0 Then Continue For
        Dim AltChars() As UShort
        If AutoWordText(WordStart, WordEnd, AltIdx, AltChars()) = 0 Then Continue For
        If Settings.AutoIgnoreCaps AndAlso CapsLockWord = 0 AndAlso AutoAllCaps(AltChars(), CharCount) Then Continue For
        Dim AltLetters As Long, AltText As String
        Dim AltKnown As Long = AutoWordKnown(AltIdx, AltChars(), CharCount, AltLetters, AltText, CapsLockWord)
        LogText &= "; «" & AltText & "» " & LayoutList(AltIdx).LocaleCode & IIf(AltKnown, " есть", " нет")
        If AltKnown = 0 Then Continue For
        If AltLetters < 2 And Settings.AutoSingleLetter = 0 Then Continue For
        If SourceKnown And AltLetters <= SourceLetters Then Continue For
        TargetIdx = AltIdx
        ReDim TargetChars(0 To CharCount - 1)
        Dim CharIdx As Long
        For CharIdx = 0 To CharCount - 1
            TargetChars(CharIdx) = AltChars(CharIdx)
        Next
        Exit For
    Next
    If TargetIdx < 0 Then
        LogAction(LogText)
        ' слова нет ни в одной раскладке - автоисправление опечатки; если
        ' оно выключено или слово не тронуло - звук «Слова нет в словаре»
        Dim UpperStart As Long, UpperLength As Long
        ' лишние повторы буквы: «dddjlbnm» - «вводить»
        If SourceKnown = 0 AndAlso AutoFixTripled(TargetWindow, WordStart, WordEnd, SourceIdx, CapsLockWord) Then Exit Sub
        If SourceKnown = 0 AndAlso SpellCoreRange(SourceChars(), CharCount, UpperStart, UpperLength) > 0 _
                AndAlso SpellCheckUpper(SourceIdx, SourceChars(), UpperStart, UpperLength) Then
            LogAction("слово «" & SourceText & "» есть в словаре " & LayoutList(SourceIdx).LocaleCode _
                & " заглавными (сокращение) - не исправляется")
            Exit Sub
        End If
        If SourceKnown = 0 And SourceLetters >= AUTOFIX_MIN_LETTERS Then
            If Settings.AutoIgnoreCaps = 0 OrElse CapsLockWord <> 0 OrElse AutoAllCaps(SourceChars(), CharCount) = 0 Then
                Dim WordFixed As Long = 0
                If Settings.AutoFix <> 0 Then WordFixed = AutoFixAnyLayout(TargetWindow, WordStart, WordEnd, _
                    SourceIdx, SourceChars(), CharCount, CapsLockWord)
                If WordFixed = 0 Then PlayEventSound(SOUND_UNKNOWN_WORD)
            End If
        End If
        Exit Sub
    End If

    ' слово и пробел - заново в другой раскладке
    ReDim Preserve TargetChars(0 To CharCount)
    TargetChars(CharCount) = 32
    AutoRetype(TargetWindow, WordStart, CharCount + 1, TargetChars(), CharCount + 1, SourceIdx, TargetIdx, LogText)
    ' пока ждали смены раскладки, набрали следующее слово
    If WordSpaceFed Then
        WordSpaceFed = 0
        AutoSwitchWord()
    End If
End Sub
