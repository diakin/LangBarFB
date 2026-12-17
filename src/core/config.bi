' ---------------------------------------------------------------------------
'  config.bi - настройки LangBarFB в langbarfb.ini рядом с exe.
'
'  [General]  AutoStart, AutoSwitch, CaretFlag, Sounds (0/1); MouseFlag -
'             флажок у указателя мыши (MOUSE_FLAG_...); Language - язык
'             интерфейса: ru, en (нет - по языку Windows)
'  [Hotkeys]  Action1..Action6 - сочетание словами: "Shift + Break",
'             пусто - не назначено
'  [Sounds]   On1..On7 (0/1), File1..File7, Beep (1 - сигнал динамика
'             вместо файла)
'  [Switch]   LShift, RShift, LCtrl, RCtrl - что делает одиночное нажатие:
'             пусто - ничего, next / prev - следующая / предыдущая
'             раскладка, код раскладки (ru-RU) - эта раскладка;
'             DoublePress (0/1) - срабатывать по двойному нажатию;
'             LangSelect - раскладка по номеру: 0 нет, 1 левый Ctrl + N,
'             2 левый Alt + N, 3 левый Win + N
'  [Keys]     CapsLock - режим (CAPS_...), ShiftCapsLock (0/1), NumLockOn,
'             ShiftBackspace, CtrlCapsLock (0/1) - эти сочетания тоже
'             исправляют последнее слово, как Break; KeepDot, KeepComma
'             (0/1) - точка, запятая при смене раскладки текста остаются
'             как есть (прежний общий ключ KeepDotComma читается для обоих)
'  [AutoSwitch] Folder - папка с hunspell\ и dict\ (пусто - рядом с exe
'             или выше); IgnoreDigits, IgnoreCaps - не переключать слова
'             с цифрами и из одних заглавных; SingleLetter - переключать
'             слова из одной буквы; Remember - слово, переключение которого
'             отменили Break, записывать в user_dict.dic (0/1);
'             Early - проверять начало слова с третьей буквы (0/1);
'             Fix - слово, которого нет ни в одном словаре, заменять
'             первым вариантом исправления Hunspell (0/1);
'             DictAsked - вопрос о скачивании словарей уже задавали (0/1);
'             EnterCheck - проверка текста перед Enter (enterguard.bi):
'             0 нет, 1 после исправления опечатки, 2 и после
'             автопереключения раскладки
'  [Rules]    Count - число правил переключения; Rule1..RuleN -
'             «условие,регистр,действие,сочетание»: условие RULE_..., регистр
'             0 - не учитывать, 1 - учитывать, действие RULE_KEEP /
'             RULE_SWITCH; Suggest (0/1), SuggestCount - предлагать правило
'             после стольких отмен автопереключения подряд
'  [Exclude]  Count - число программ-исключений; App1..AppN - имя exe
'             (game.exe): пока активно окно такой программы, клавиши не
'             перехватываются (exclude.bi)
'  Настройки LangBarXX (langbarxx.ini) не читаются: у LangBarFB свой ini.
'
'  Часть LangBarFB (https://github.com/diakin/LangBarFB), лицензия LGPL-3.0
'  (COPYING.LESSER и COPYING в корне репозитория).
' ---------------------------------------------------------------------------

#pragma once

#include once "winapi.bi"
#include once "lang.bi"
#include once "userdata.bi"

Const HOTKEY_ACTION_COUNT = 6
' номера действий горячих клавиш (с 0)
Const ACTION_UNDO_CONVERT = 0       ' отменить конвертацию раскладки
Const ACTION_CONVERT_SELECTION = 1  ' сменить раскладку выделенного текста
Const ACTION_TOGGLE_CASE = 2        ' сменить регистр выделенного текста
Const ACTION_TRANSLIT = 3           ' транслитерировать выделенный текст
Const ACTION_SPELL_FIX = 4          ' исправить опечатку в последнем слове
Const ACTION_ADD_WORD = 5           ' добавить слово в словарь пользователя

Const SOUND_EVENT_COUNT = 7
Const SOUND_AUTOSWITCH = 0          ' автопереключение раскладки
Const SOUND_UNDO_AUTOSWITCH = 1     ' отмена автопереключения / конвертации
Const SOUND_CONVERT_SELECTION = 2   ' конвертация выделенного текста
Const SOUND_CONVERT_CLIPBOARD = 3   ' конвертация текста в буфере (позже)
Const SOUND_SPELL_FIX = 4           ' исправление опечатки (Ctrl + Break и автоисправление)
Const SOUND_ADD_WORD = 5            ' слово добавлено в словарь пользователя
Const SOUND_UNKNOWN_WORD = 6        ' набранного слова нет ни в одном словаре (и его не исправили)

' одиночные клавиши (номер = VK_LSHIFT..VK_RCONTROL - &hA0)
Const SOLO_KEY_COUNT = 4
Dim Shared SoloKeyIniNames(0 To SOLO_KEY_COUNT - 1) As ZString * 8 = {"LShift", "RShift", "LCtrl", "RCtrl"}
Dim Shared SoloKeyTitles(0 To SOLO_KEY_COUNT - 1) As ZString * 16 = {"Левый Shift", "Правый Shift", "Левый Ctrl", "Правый Ctrl"}

' режимы Caps Lock
Const CAPS_NORMAL = 0       ' как обычно
Const CAPS_OFF = 1          ' не действует
Const CAPS_SWITCH = 2       ' следующая раскладка
Const CAPS_UNDO_WORD = 3    ' последнее слово в другой раскладке (как Break)
Const CAPS_INVERT_CASE = 4  ' регистр выделенного текста (как Alt + Break)

' флажок у указателя мыши
Const MOUSE_FLAG_OFF = 0        ' нет
Const MOUSE_FLAG_ALWAYS = 1     ' всегда
Const MOUSE_FLAG_ON_CHANGE = 2  ' несколько секунд после смены раскладки
Const MOUSE_FLAG_SHOW_MS = 3000 ' сколько секунд - как Cursor_Show LangBarXX

' правила переключения: условие - где в слове сочетание
Const RULE_WHOLE = 0        ' слово целиком
Const RULE_START = 1        ' начало слова
Const RULE_END = 2          ' конец слова
Const RULE_PART = 3         ' любая часть слова
' действие
Const RULE_KEEP = 0         ' не переключать
Const RULE_SWITCH = 1       ' переключать
Const MAX_RULES = 200
Const MAX_EXCLUDE_APPS = 100

Type SwitchRule
    RuleText As String      ' сочетание (в кодировке Windows)
    Condition As Long
    MatchCase As Long
    Action As Long
End Type

Dim Shared RuleConditionNames(0 To 3) As ZString * 24 = {"Слово целиком", "Начало слова", "Конец слова", "Любая часть слова"}
Dim Shared RuleCaseNames(0 To 1) As ZString * 16 = {"Не учитывать", "Учитывать"}
Dim Shared RuleActionNames(0 To 1) As ZString * 16 = {"Не переключать", "Переключать"}

Type AppSettings
    AutoStart As Long
    AutoSwitch As Long
    CaretFlag As Long
    SoundsOn As Long
    SoundBeep As Long
    Hotkey(0 To HOTKEY_ACTION_COUNT - 1) As String
    SoundOn(0 To SOUND_EVENT_COUNT - 1) As Long
    SoundFile(0 To SOUND_EVENT_COUNT - 1) As String
    SoloKeyAction(0 To SOLO_KEY_COUNT - 1) As String
    DoublePress As Long
    LangSelect As Long
    CapsMode As Long
    ShiftCaps As Long
    NumLockOn As Long
    ShiftBackspace As Long
    CtrlCaps As Long
    KeepDot As Long
    KeepComma As Long
    SpellFolder As String
    AutoIgnoreDigits As Long
    AutoIgnoreCaps As Long
    AutoSingleLetter As Long
    AutoRemember As Long
    AutoFix As Long
    ' 1 - автоисправление ставит первый вариант всегда, 0 - только очевидный
    AutoFixAlways As Long
    ' проверка текста перед Enter: ENTER_CHECK_... (enterguard.bi)
    EnterCheck As Long
    DictAsked As Long
    AutoEarly As Long
    MouseFlag As Long
    Language As String
    RuleCount As Long
    Rule(0 To MAX_RULES - 1) As SwitchRule
    SuggestRule As Long
    SuggestCount As Long
    ' программы-исключения: имена exe строчными буквами, "|a.exe|b.exe|"
    ' (пусто - исключений нет)
    ExcludeApps As String
End Type

Dim Shared Settings As AppSettings

Dim Shared HotkeyActionNames(0 To HOTKEY_ACTION_COUNT - 1) As ZString * 48 = { _
    "Отменить конвертацию раскладки", _
    "Сменить раскладку выделенного текста", _
    "Сменить регистр выделенного текста", _
    "Транслитерировать выделенный текст", _
    "Исправить опечатку в последнем слове", _
    "Добавить слово в словарь"}
Dim Shared HotkeyDefaults(0 To HOTKEY_ACTION_COUNT - 1) As ZString * 32 = { _
    "Break", "Shift + Break", "Alt + Break", "Alt + Scroll Lock", "Ctrl + Break", "Ctrl + Scroll Lock"}

Dim Shared SoundEventNames(0 To SOUND_EVENT_COUNT - 1) As ZString * 48 = { _
    "Автопереключение раскладки", _
    "Отмена автопереключения", _
    "Конвертация выделенного текста", _
    "Конвертация текста в буфере", _
    "Исправление опечатки", _
    "Добавление слова в словарь", _
    "Слова нет в словаре"}
' файлы - из папки sounds LangBarXX
Dim Shared SoundDefaults(0 To SOUND_EVENT_COUNT - 1) As ZString * 48 = { _
    "sounds\autocorrect.wav", "sounds\undo.wav", "sounds\autoreplace.wav", "sounds\autoreplace.wav", _
    "sounds\autocorrect.wav", "sounds\undo.wav", "sounds\autoreplace.wav"}

' Имя программы-исключения как в списке: только имя файла, строчными
' буквами, без кавычек; без расширения - добавляется .exe
Function ExcludeNormalize(ByRef UserText As String) As String
    Dim AppName As String = Trim(UserText)
    AppName = Trim(AppName, Chr(34))
    Dim SlashPos As Long = InStrRev(AppName, Any "\/")
    If SlashPos > 0 Then AppName = Mid(AppName, SlashPos + 1)
    AppName = Trim(LCase(AppName))
    ' "|" разделяет имена в списке
    If AppName = "" OrElse InStr(AppName, "|") > 0 Then Return ""
    If InStr(AppName, ".") = 0 Then AppName &= ".exe"
    Return AppName
End Function

Function ConfigFileName() As String
    Return ExePath & "\langbarfb.ini"
End Function

' Файл правил переключения: userdata\rules.ini, если есть папка userdata
' (userdata.bi), иначе langbarfb.ini
Function RulesFileName() As String
    Dim FolderPath As String = UserDataFolder()
    If FolderPath <> "" Then Return FolderPath & "\rules.ini"
    Return ConfigFileName()
End Function

Private Function IniReadIn(ByRef FileName As String, ByRef Section As String, ByRef KeyName As String, _
        ByRef DefaultValue As String) As String
    Dim ValueBuffer As ZString * 1024
    LbGetPrivateProfileString(StrPtr(Section), StrPtr(KeyName), StrPtr(DefaultValue), _
        @ValueBuffer, 1024, StrPtr(FileName))
    Return ValueBuffer
End Function

Private Sub IniWriteIn(ByRef FileName As String, ByRef Section As String, ByRef KeyName As String, ByRef Value As String)
    LbWritePrivateProfileString(StrPtr(Section), StrPtr(KeyName), StrPtr(Value), StrPtr(FileName))
End Sub

Private Function IniRead(ByRef Section As String, ByRef KeyName As String, ByRef DefaultValue As String) As String
    Return IniReadIn(ConfigFileName(), Section, KeyName, DefaultValue)
End Function

Private Sub IniWrite(ByRef Section As String, ByRef KeyName As String, ByRef Value As String)
    IniWriteIn(ConfigFileName(), Section, KeyName, Value)
End Sub

Private Function IniReadFlag(ByRef Section As String, ByRef KeyName As String, ByVal DefaultValue As Long) As Long
    Return IIf(Val(IniRead(Section, KeyName, Str(DefaultValue))) <> 0, 1, 0)
End Function

Sub ConfigLoad()
    With Settings
        .AutoStart = IniReadFlag("General", "AutoStart", 0)
        .AutoSwitch = IniReadFlag("General", "AutoSwitch", 1)
        .CaretFlag = IniReadFlag("General", "CaretFlag", 1)
        .SoundsOn = IniReadFlag("General", "Sounds", 1)
        .SoundBeep = IniReadFlag("Sounds", "Beep", 0)
        Dim ItemIdx As Long
        For ItemIdx = 0 To HOTKEY_ACTION_COUNT - 1
            ' "-" в файле - сочетание снято пользователем (пустое значение
            ' GetPrivateProfileString не отличает от отсутствующего)
            .Hotkey(ItemIdx) = IniRead("Hotkeys", "Action" & (ItemIdx + 1), HotkeyDefaults(ItemIdx))
            If .Hotkey(ItemIdx) = "-" Then .Hotkey(ItemIdx) = ""
        Next
        For ItemIdx = 0 To SOUND_EVENT_COUNT - 1
            .SoundOn(ItemIdx) = IniReadFlag("Sounds", "On" & (ItemIdx + 1), 1)
            .SoundFile(ItemIdx) = IniRead("Sounds", "File" & (ItemIdx + 1), SoundDefaults(ItemIdx))
        Next
        For ItemIdx = 0 To SOLO_KEY_COUNT - 1
            .SoloKeyAction(ItemIdx) = IniRead("Switch", SoloKeyIniNames(ItemIdx), "")
        Next
        .DoublePress = IniReadFlag("Switch", "DoublePress", 0)
        .LangSelect = ValInt(IniRead("Switch", "LangSelect", "0"))
        If .LangSelect < 0 Or .LangSelect > 3 Then .LangSelect = 0
        .CapsMode = ValInt(IniRead("Keys", "CapsLock", "0"))
        If .CapsMode < CAPS_NORMAL Or .CapsMode > CAPS_INVERT_CASE Then .CapsMode = CAPS_NORMAL
        .ShiftCaps = IniReadFlag("Keys", "ShiftCapsLock", 1)
        .NumLockOn = IniReadFlag("Keys", "NumLockOn", 0)
        .ShiftBackspace = IniReadFlag("Keys", "ShiftBackspace", 0)
        .CtrlCaps = IniReadFlag("Keys", "CtrlCapsLock", 0)
        Dim KeepBoth As Long = IniReadFlag("Keys", "KeepDotComma", 0)
        .KeepDot = IniReadFlag("Keys", "KeepDot", KeepBoth)
        .KeepComma = IniReadFlag("Keys", "KeepComma", KeepBoth)
        .SpellFolder = IniRead("AutoSwitch", "Folder", "")
        .AutoIgnoreDigits = IniReadFlag("AutoSwitch", "IgnoreDigits", 1)
        .AutoIgnoreCaps = IniReadFlag("AutoSwitch", "IgnoreCaps", 1)
        .AutoSingleLetter = IniReadFlag("AutoSwitch", "SingleLetter", 0)
        .AutoRemember = IniReadFlag("AutoSwitch", "Remember", 1)
        .AutoFix = IniReadFlag("AutoSwitch", "Fix", 0)
        .AutoFixAlways = IniReadFlag("AutoSwitch", "FixAlways", 1)
        .EnterCheck = ValInt(IniRead("AutoSwitch", "EnterCheck", "1"))
        If .EnterCheck < 0 Or .EnterCheck > 2 Then .EnterCheck = 1
        .DictAsked = IniReadFlag("AutoSwitch", "DictAsked", 0)
        .AutoEarly = IniReadFlag("AutoSwitch", "Early", 1)
        .MouseFlag = ValInt(IniRead("General", "MouseFlag", Str(MOUSE_FLAG_ON_CHANGE)))
        If .MouseFlag < MOUSE_FLAG_OFF Or .MouseFlag > MOUSE_FLAG_ON_CHANGE Then .MouseFlag = MOUSE_FLAG_ON_CHANGE
        .RuleCount = 0
        ' правила - из userdata\rules.ini; пока его нет (первый запуск с
        ' папкой userdata) - из langbarfb.ini, при сохранении они переедут
        Dim RulesFile As String = RulesFileName()
        If RulesFile <> ConfigFileName() AndAlso IniReadIn(RulesFile, "Rules", "Count", "") = "" Then RulesFile = ConfigFileName()
        Dim RuleTotal As Long = ValInt(IniReadIn(RulesFile, "Rules", "Count", "0"))
        If RuleTotal > MAX_RULES Then RuleTotal = MAX_RULES
        For ItemIdx = 1 To RuleTotal
            Dim RuleLine As String = IniReadIn(RulesFile, "Rules", "Rule" & ItemIdx, "")
            Dim FieldValues(0 To 2) As Long, FieldIdx As Long, CommaPos As Long
            For FieldIdx = 0 To 2
                CommaPos = InStr(RuleLine, ",")
                If CommaPos = 0 Then Exit For
                FieldValues(FieldIdx) = ValInt(Left(RuleLine, CommaPos - 1))
                RuleLine = Mid(RuleLine, CommaPos + 1)
            Next
            If FieldIdx < 3 Or RuleLine = "" Then Continue For
            If FieldValues(0) < RULE_WHOLE Or FieldValues(0) > RULE_PART Then Continue For
            With .Rule(.RuleCount)
                .RuleText = RuleLine
                .Condition = FieldValues(0)
                .MatchCase = IIf(FieldValues(1) <> 0, 1, 0)
                .Action = IIf(FieldValues(2) = RULE_SWITCH, RULE_SWITCH, RULE_KEEP)
            End With
            .RuleCount += 1
        Next
        .SuggestRule = IIf(Val(IniReadIn(RulesFile, "Rules", "Suggest", "1")) <> 0, 1, 0)
        .SuggestCount = ValInt(IniReadIn(RulesFile, "Rules", "SuggestCount", "2"))
        If .SuggestCount < 1 Or .SuggestCount > 99 Then .SuggestCount = 2
        .ExcludeApps = ""
        Dim AppTotal As Long = ValInt(IniRead("Exclude", "Count", "0"))
        If AppTotal > MAX_EXCLUDE_APPS Then AppTotal = MAX_EXCLUDE_APPS
        For ItemIdx = 1 To AppTotal
            Dim AppName As String = ExcludeNormalize(IniRead("Exclude", "App" & ItemIdx, ""))
            If AppName = "" OrElse InStr(.ExcludeApps, "|" & AppName & "|") > 0 Then Continue For
            If .ExcludeApps = "" Then .ExcludeApps = "|"
            .ExcludeApps &= AppName & "|"
        Next
        .Language = LCase(IniRead("General", "Language", ""))
        ' по умолчанию английский, независимо от языка Windows
        If .Language <> "ru" And .Language <> "en" Then .Language = "en"
    End With
End Sub

Sub ConfigSave()
    With Settings
        IniWrite("General", "AutoStart", Str(.AutoStart))
        IniWrite("General", "AutoSwitch", Str(.AutoSwitch))
        IniWrite("General", "CaretFlag", Str(.CaretFlag))
        IniWrite("General", "Sounds", Str(.SoundsOn))
        IniWrite("Sounds", "Beep", Str(.SoundBeep))
        Dim ItemIdx As Long
        For ItemIdx = 0 To HOTKEY_ACTION_COUNT - 1
            IniWrite("Hotkeys", "Action" & (ItemIdx + 1), IIf(.Hotkey(ItemIdx) = "", "-", .Hotkey(ItemIdx)))
        Next
        For ItemIdx = 0 To SOUND_EVENT_COUNT - 1
            IniWrite("Sounds", "On" & (ItemIdx + 1), Str(.SoundOn(ItemIdx)))
            IniWrite("Sounds", "File" & (ItemIdx + 1), .SoundFile(ItemIdx))
        Next
        For ItemIdx = 0 To SOLO_KEY_COUNT - 1
            IniWrite("Switch", SoloKeyIniNames(ItemIdx), .SoloKeyAction(ItemIdx))
        Next
        IniWrite("Switch", "DoublePress", Str(.DoublePress))
        IniWrite("Switch", "LangSelect", Str(.LangSelect))
        IniWrite("Keys", "CapsLock", Str(.CapsMode))
        IniWrite("Keys", "ShiftCapsLock", Str(.ShiftCaps))
        IniWrite("Keys", "NumLockOn", Str(.NumLockOn))
        IniWrite("Keys", "ShiftBackspace", Str(.ShiftBackspace))
        IniWrite("Keys", "CtrlCapsLock", Str(.CtrlCaps))
        IniWrite("Keys", "KeepDot", Str(.KeepDot))
        IniWrite("Keys", "KeepComma", Str(.KeepComma))
        ' общий ключ прежних версий больше не нужен
        Dim KeysSection As String = "Keys", OldKeyName As String = "KeepDotComma"
        Dim IniName As String = ConfigFileName()
        LbWritePrivateProfileString(StrPtr(KeysSection), StrPtr(OldKeyName), 0, StrPtr(IniName))
        IniWrite("AutoSwitch", "Folder", .SpellFolder)
        IniWrite("AutoSwitch", "IgnoreDigits", Str(.AutoIgnoreDigits))
        IniWrite("AutoSwitch", "IgnoreCaps", Str(.AutoIgnoreCaps))
        IniWrite("AutoSwitch", "SingleLetter", Str(.AutoSingleLetter))
        IniWrite("AutoSwitch", "Remember", Str(.AutoRemember))
        IniWrite("AutoSwitch", "Fix", Str(.AutoFix))
        IniWrite("AutoSwitch", "FixAlways", Str(.AutoFixAlways))
        IniWrite("AutoSwitch", "EnterCheck", Str(.EnterCheck))
        IniWrite("AutoSwitch", "DictAsked", Str(.DictAsked))
        IniWrite("AutoSwitch", "Early", Str(.AutoEarly))
        IniWrite("General", "MouseFlag", Str(.MouseFlag))
        IniWrite("General", "Language", .Language)
        ' прежние правила - целиком: удалённые не должны остаться в файле.
        ' С папкой userdata правила - в rules.ini, из langbarfb.ini раздел убирается.
        Dim RulesSection As String = "Rules", FileName As String = ConfigFileName()
        Dim RulesFile As String = RulesFileName()
        LbWritePrivateProfileString(StrPtr(RulesSection), 0, 0, StrPtr(FileName))
        If RulesFile <> FileName Then LbWritePrivateProfileString(StrPtr(RulesSection), 0, 0, StrPtr(RulesFile))
        IniWriteIn(RulesFile, "Rules", "Count", Str(.RuleCount))
        For ItemIdx = 0 To .RuleCount - 1
            With .Rule(ItemIdx)
                IniWriteIn(RulesFile, "Rules", "Rule" & (ItemIdx + 1), .Condition & "," & .MatchCase & "," & .Action & "," & .RuleText)
            End With
        Next
        IniWriteIn(RulesFile, "Rules", "Suggest", Str(.SuggestRule))
        IniWriteIn(RulesFile, "Rules", "SuggestCount", Str(.SuggestCount))
        ' исключения - тоже целиком
        Dim ExcludeSection As String = "Exclude"
        LbWritePrivateProfileString(StrPtr(ExcludeSection), 0, 0, StrPtr(FileName))
        Dim AppCount As Long, AppList As String = .ExcludeApps
        Dim BarPos As Long = InStr(2, AppList, "|")
        While BarPos > 0
            AppCount += 1
            IniWrite("Exclude", "App" & AppCount, Mid(AppList, 2, BarPos - 2))
            AppList = Mid(AppList, BarPos)
            BarPos = InStr(2, AppList, "|")
        Wend
        IniWrite("Exclude", "Count", Str(AppCount))
    End With
End Sub

' Запуск при входе в Windows: значение LangBarFB в HKCU\...\Run
Sub ConfigApplyAutoStart(ByVal Enabled As Long)
    Dim RunKey As Any Ptr
    If LbRegOpenKeyEx(LB_HKEY_CURRENT_USER, "Software\Microsoft\Windows\CurrentVersion\Run", _
            0, LB_KEY_SET_VALUE, RunKey) <> 0 Then Exit Sub
    If Enabled Then
        Dim ExeName As ZString * 1024
        LbGetModuleFileName(0, @ExeName, 1024)
        Dim CommandLine As String = """" & ExeName & """"
        LbRegSetValueEx(RunKey, "LangBarFB", 0, LB_REG_SZ, StrPtr(CommandLine), Len(CommandLine) + 1)
    Else
        LbRegDeleteValue(RunKey, "LangBarFB")
    End If
    LbRegCloseKey(RunKey)
End Sub

' Полный путь к звуковому файлу: относительный - от папки exe, а если там
' нет - на уровень выше (как папка flags)
Function SoundPath(ByRef FileName As String) As String
    If FileName = "" Then Return ""
    If Mid(FileName, 2, 1) = ":" Or Left(FileName, 2) = "\\" Then Return FileName
    If FileExists(ExePath & "\" & FileName) Then Return ExePath & "\" & FileName
    Return ExePath & "\..\" & FileName
End Function

Sub PlayEventSound(ByVal EventIdx As Long)
    If Settings.SoundsOn = 0 Or Settings.SoundOn(EventIdx) = 0 Then Exit Sub
    If Settings.SoundBeep Then
        LbMessageBeep(&hFFFFFFFF)
        Exit Sub
    End If
    Dim FullPath As String = SoundPath(Settings.SoundFile(EventIdx))
    If FullPath = "" Then Exit Sub
    LbPlaySound(StrPtr(FullPath), 0, LB_SND_FILENAME Or LB_SND_ASYNC Or LB_SND_NODEFAULT)
End Sub

' Сброс к значениям по умолчанию. Прежний langbarfb.ini копируется в
' backup\langbarfb_ГГГГ.ММ.ДД_ЧЧ.ММ.СС.ini рядом с exe (как бэкап LangBarXX,
' только без zip). Язык интерфейса и «словари уже предлагали» остаются.
' Возвращает имя копии ("" - ini не было или копия не записалась).
Function ConfigReset() As String
    Dim FileName As String = ConfigFileName()
    Dim BackupName As String
    If FileExists(FileName) Then
        Dim BackupFolder As String = ExePath & "\backup"
        LbCreateDirectory(StrPtr(BackupFolder), 0)
        ' Date - мм-дд-гггг, Time - чч:мм:сс
        Dim DateText As String = Date, TimeText As String = Time
        BackupName = BackupFolder & "\langbarfb_" & Mid(DateText, 7, 4) & "." & Left(DateText, 2) & "." _
            & Mid(DateText, 4, 2) & "_" & Left(TimeText, 2) & "." & Mid(TimeText, 4, 2) & "." & Right(TimeText, 2) & ".ini"
        If LbCopyFile(StrPtr(FileName), StrPtr(BackupName), 0) = 0 Then BackupName = ""
        LbDeleteFile(StrPtr(FileName))
    End If
    Dim KeepLanguage As String = Settings.Language
    Dim KeepDictAsked As Long = Settings.DictAsked
    ConfigLoad()
    Settings.Language = KeepLanguage
    Settings.DictAsked = KeepDictAsked
    ConfigSave()
    Return BackupName
End Function
