' ---------------------------------------------------------------------------
'  exclude.bi - программы-исключения: пока активно окно такой программы
'  (например, игры), хук клавиатуры нажатия не перехватывает - ни горячие
'  клавиши, ни одиночные Shift/Ctrl, ни автопереключение.
'
'  Список - Settings.ExcludeApps (имена exe, [Exclude] в langbarfb.ini).
'  ExcludeApply подключает проверку к хуку (KbBypassCheck, kbhook.bi);
'  хук вызывает её только при смене активного окна. Флажки у каретки и у
'  указателя мыши над окном такой программы не показываются: окно поверх
'  полноэкранной игры может её свернуть.
'
'  Часть LangBarFB (https://github.com/diakin/LangBarFB), лицензия LGPL-3.0
'  (COPYING.LESSER и COPYING в корне репозитория).
' ---------------------------------------------------------------------------

#pragma once

#include once "winapi.bi"
#include once "kbhook.bi"
#include once "config.bi"

' Имя exe процесса окна строчными буквами, без папки ("" - не узнать)
Function ExeNameOfWindow(ByVal WindowHandle As Any Ptr) As String
    If WindowHandle = 0 Then Return ""
    Dim ProcessId As ULong
    LbGetWindowThreadProcessId(WindowHandle, @ProcessId)
    If ProcessId = 0 Then Return ""
    Dim ProcessHandle As Any Ptr = LbOpenProcess(LB_PROCESS_QUERY_LIMITED_INFORMATION, 0, ProcessId)
    If ProcessHandle = 0 Then Return ""
    Dim ExePathBuffer As ZString * 1024
    Dim PathSize As ULong = 1024
    Dim NameFound As Long = LbQueryFullProcessImageName(ProcessHandle, 0, @ExePathBuffer, @PathSize)
    LbCloseHandle(ProcessHandle)
    If NameFound = 0 Then Return ""
    Dim FullPath As String = ExePathBuffer
    Return LCase(Mid(FullPath, InStrRev(FullPath, "\") + 1))
End Function

' Окно программы из списка исключений: 1 - не перехватывать
Function ExcludeIsWindowExcluded(ByVal WindowHandle As Any Ptr) As Long
    If Settings.ExcludeApps = "" Then Return 0
    Dim AppName As String = ExeNameOfWindow(WindowHandle)
    If AppName = "" Then Return 0
    Return IIf(InStr(Settings.ExcludeApps, "|" & AppName & "|") > 0, 1, 0)
End Function

' Окно, для которого последний раз проверяли из таймеров, и ответ
Dim Shared ExcludeLastWindow As Any Ptr
Dim Shared ExcludeLastResult As Long

' Активное окно - программа-исключение (для таймеров флажков: имя exe
' ищется, только когда окно сменилось)
Function ExcludeIsForeground() As Long
    If Settings.ExcludeApps = "" Then Return 0
    Dim ActiveWindow As Any Ptr = LbGetForegroundWindow()
    If ActiveWindow <> ExcludeLastWindow Then
        ExcludeLastWindow = ActiveWindow
        ExcludeLastResult = ExcludeIsWindowExcluded(ActiveWindow)
    End If
    Return ExcludeLastResult
End Function

' Список поменялся (запуск, окно настроек). Пустой список - проверки нет
' совсем, хук не тратит на неё время.
Sub ExcludeApply()
    If Settings.ExcludeApps = "" Then
        KbBypassCheck = 0
    Else
        KbBypassCheck = @ExcludeIsWindowExcluded
    End If
    KbBypassReset()
    ExcludeLastWindow = 0
    ExcludeLastResult = 0
End Sub
