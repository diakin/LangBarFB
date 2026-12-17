' ---------------------------------------------------------------------------
'  enterguard.bi - проверка текста перед Enter.
'
'  Если с последнего Enter программа сама поменяла набранный текст
'  (автоисправление опечатки, а с EnterCheck=2 и автопереключение
'  раскладки), первое нажатие Enter в этом окне не доходит до окна:
'  программа подаёт 4 звуковых сигнала, чтобы текст проверили глазами.
'  Следующее нажатие Enter проходит как обычно.
'
'  Счёт ведётся для одного окна - того, где было последнее исправление.
'  Исправление в другом окне начинает счёт заново, а Enter в другом окне
'  счёт сбрасывает и не задерживается. Тайм-аута нет: длинный текст
'  набирают долго, и проверка нужна и через полчаса.
'
'  EnterGuardFilter вызывается в обработчике хука (KeyFilterAll,
'  switchkeys.bi); хук и главная программа работают в одном потоке, так
'  что EnterGuardCount и EnterGuardWindow меняются без блокировок.
'  Сигналы звучат в отдельном потоке: Beep ждёт конца звука, а главный
'  поток должен быстро отвечать хуку.
'
'  Часть LangBarFB (https://github.com/diakin/LangBarFB), лицензия LGPL-3.0
'  (COPYING.LESSER и COPYING в корне репозитория).
' ---------------------------------------------------------------------------

#pragma once

#include once "winapi.bi"
#include once "kbhook.bi"
#include once "config.bi"

' Settings.EnterCheck
Const ENTER_CHECK_OFF = 0
Const ENTER_CHECK_FIX = 1       ' только исправления опечаток
Const ENTER_CHECK_ALL = 2       ' и автопереключение раскладки

Const ENTER_BEEP_COUNT = 4
Const ENTER_BEEP_HZ = 1000
Const ENTER_BEEP_MS = 100
Const ENTER_BEEP_PAUSE_MS = 70

' исправлений с последнего Enter и окно, где они были
Dim Shared EnterGuardCount As Long
Dim Shared EnterGuardWindow As Any Ptr
' Enter задержан: его повторы и отпускание тоже глотаются
Dim Shared EnterGuardHeld As Long
' окну хука уходит это сообщение (WParam - число исправлений)
Dim Shared EnterGuardNotifyWindow As Any Ptr
Dim Shared EnterGuardMessage As ULong
' сигналы ещё звучат
Dim Shared EnterGuardBeeping As Long

Sub EnterGuardStart(ByVal NotifyWindow As Any Ptr, ByVal NotifyMessage As ULong)
    EnterGuardNotifyWindow = NotifyWindow
    EnterGuardMessage = NotifyMessage
End Sub

' Программа поменяла текст в окне TargetWindow. IsLayoutSwitch = 1 -
' автопереключение раскладки, 0 - исправление опечатки.
Sub EnterGuardNote(ByVal TargetWindow As Any Ptr, ByVal IsLayoutSwitch As Long)
    If Settings.EnterCheck = ENTER_CHECK_OFF Then Exit Sub
    If IsLayoutSwitch <> 0 And Settings.EnterCheck <> ENTER_CHECK_ALL Then Exit Sub
    If TargetWindow <> EnterGuardWindow Then
        EnterGuardWindow = TargetWindow
        EnterGuardCount = 0
    End If
    EnterGuardCount += 1
End Sub

Sub EnterGuardReset()
    EnterGuardCount = 0
    EnterGuardWindow = 0
End Sub

' Вызывается в обработчике хука: 1 - проглотить нажатие
Function EnterGuardFilter(ByRef KeyEvent As KbEvent) As Long
    If KeyEvent.IsInjected Then Return 0
    If KeyEvent.VirtualKey <> LB_VK_RETURN Then Return 0
    If KeyEvent.IsKeyUp Then
        If EnterGuardHeld Then
            EnterGuardHeld = 0
            Return 1
        End If
        Return 0
    End If
    ' повтор удерживаемого задержанного Enter
    If EnterGuardHeld Then Return 1
    If EnterGuardCount = 0 Then Return 0
    ' Alt + Enter и Win + Enter - команды, а не конец ввода
    If (KeyEvent.Modifiers And (KB_MOD_ALT Or KB_MOD_WIN)) <> 0 Then Return 0
    Dim FixCount As Long = EnterGuardCount
    Dim FixWindow As Any Ptr = EnterGuardWindow
    ' и задержанный, и пропущенный Enter закрывают этот ввод
    EnterGuardReset()
    If Settings.EnterCheck = ENTER_CHECK_OFF Then Return 0
    ' Enter в другом окне - другой ввод
    If LbGetForegroundWindow() <> FixWindow Then Return 0
    EnterGuardHeld = 1
    If EnterGuardNotifyWindow <> 0 Then
        LbPostMessage(EnterGuardNotifyWindow, EnterGuardMessage, Cast(UInteger, FixCount), 0)
    End If
    Return 1
End Function

' Поток сигналов: только вызовы Windows, без рантайма FreeBASIC
Private Function EnterGuardBeepProc stdcall (ByVal Param As Any Ptr) As ULong
    Dim BeepIdx As Long
    For BeepIdx = 1 To ENTER_BEEP_COUNT
        LbBeep(ENTER_BEEP_HZ, ENTER_BEEP_MS)
        If BeepIdx < ENTER_BEEP_COUNT Then LbSleep(ENTER_BEEP_PAUSE_MS)
    Next
    EnterGuardBeeping = 0
    Return 0
End Function

' 4 сигнала, не задерживая главный поток
Sub EnterGuardBeep()
    If EnterGuardBeeping Then Exit Sub
    EnterGuardBeeping = 1
    Dim ThreadHandle As Any Ptr = LbCreateThread(0, 0, @EnterGuardBeepProc, 0, 0, 0)
    If ThreadHandle = 0 Then
        EnterGuardBeeping = 0
        Exit Sub
    End If
    LbCloseHandle(ThreadHandle)
End Sub
