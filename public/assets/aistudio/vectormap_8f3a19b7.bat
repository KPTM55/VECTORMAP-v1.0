@echo off
title VectorMap - Dual Berettas
set "VM_SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$raw = [IO.File]::ReadAllText($env:VM_SELF); $s = '::#' + 'VM_PS1' + '#'; $e = '::#' + 'VM_PS1_END' + '#'; $i = $raw.IndexOf($s); if ($i -ge 0) { $rest = $raw.Substring($i + $s.Length); $j = $rest.IndexOf($e); if ($j -ge 0) { $rest = $rest.Substring(0, $j) }; Invoke-Expression $rest }"
if errorlevel 1 pause
exit /b
::#VM_PS1#
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @"
using System;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Threading;
public static class VectorMapWin32 {
  private const int WH_MOUSE_LL = 14;
  private const int WM_MOUSEMOVE = 0x0200;
  private const int WM_LBUTTONDOWN = 0x0201;
  private const int WM_LBUTTONUP = 0x0202;
  private const int WM_MOUSEWHEEL = 0x020A;
  private const uint WM_QUIT = 0x0012;
  private const uint LLMHF_INJECTED = 0x00000001;
  private delegate IntPtr LowLevelMouseProc(int nCode, IntPtr wParam, IntPtr lParam);
  [StructLayout(LayoutKind.Sequential)] private struct POINT { public int x; public int y; }
  [StructLayout(LayoutKind.Sequential)] private struct MSLLHOOKSTRUCT { public POINT pt; public uint mouseData; public uint flags; public uint time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Sequential)] private struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam; public IntPtr lParam; public uint time; public POINT pt; }
  [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vKey);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, int dx, int dy, uint dwData, UIntPtr dwExtraInfo);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr hWnd, int nIndex);
  [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);
  [DllImport("user32.dll")] private static extern bool GetCursorPos(out POINT lpPoint);
  [DllImport("user32.dll")] private static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] private static extern bool ClipCursor(IntPtr lpRect);
  [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] private static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] private static extern bool BringWindowToTop(IntPtr hWnd);
  [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
  [DllImport("user32.dll")] private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
  [StructLayout(LayoutKind.Sequential)] private struct XINPUT_GAMEPAD { public ushort wButtons; public byte bLeftTrigger; public byte bRightTrigger; public short sThumbLX; public short sThumbLY; public short sThumbRX; public short sThumbRY; }
  [StructLayout(LayoutKind.Sequential)] private struct XINPUT_STATE { public uint dwPacketNumber; public XINPUT_GAMEPAD Gamepad; }
  [DllImport("xinput1_4.dll", EntryPoint = "XInputGetState")] private static extern uint XInputGetState14(uint dwUserIndex, out XINPUT_STATE pState);
  [DllImport("xinput9_1_0.dll", EntryPoint = "XInputGetState")] private static extern uint XInputGetState91(uint dwUserIndex, out XINPUT_STATE pState);
  [DllImport("winmm.dll")] private static extern uint timeBeginPeriod(uint uPeriod);
  [DllImport("winmm.dll")] private static extern uint timeEndPeriod(uint uPeriod);
  private static volatile bool _highResTimer = false;
  public static bool HasHighResTimer() { return _highResTimer; }
  public static void BeginHighResTimer() {
    if (_highResTimer) return;
    try { if (timeBeginPeriod(1) == 0) { _highResTimer = true; } } catch {}
  }
  public static void EndHighResTimer() {
    if (!_highResTimer) return;
    try { timeEndPeriod(1); } catch {}
    _highResTimer = false;
  }
  public static void GetMousePos(out int x, out int y) { POINT pt; GetCursorPos(out pt); x = pt.x; y = pt.y; }
  public static bool GetStick(out float sx, out float sy) {
    sx = 0f; sy = 0f;
    for (uint i = 0; i < 4; i++) {
      XINPUT_STATE st = new XINPUT_STATE();
      uint res = 1;
      try { res = XInputGetState14(i, out st); } catch { try { res = XInputGetState91(i, out st); } catch { return false; } }
      if (res == 0) {
        float lx = st.Gamepad.sThumbLX / 32768f;
        float ly = -st.Gamepad.sThumbLY / 32768f;
        if (Math.Sqrt(lx * lx + ly * ly) >= 0.25) { sx = lx; sy = ly; return true; }
        float rx = st.Gamepad.sThumbRX / 32768f;
        float ry = -st.Gamepad.sThumbRY / 32768f;
        if (Math.Sqrt(rx * rx + ry * ry) >= 0.25) { sx = rx; sy = ry; return true; }
      }
    }
    return false;
  }
  [DllImport("user32.dll", SetLastError = true)] private static extern IntPtr SetWindowsHookEx(int idHook, LowLevelMouseProc lpfn, IntPtr hMod, uint dwThreadId);
  [DllImport("user32.dll", SetLastError = true)] private static extern bool UnhookWindowsHookEx(IntPtr hhk);
  [DllImport("user32.dll")] private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
  [DllImport("user32.dll")] private static extern int GetMessage(out MSG lpMsg, IntPtr hWnd, uint wMsgFilterMin, uint wMsgFilterMax);
  [DllImport("user32.dll")] private static extern bool TranslateMessage(ref MSG lpMsg);
  [DllImport("user32.dll")] private static extern IntPtr DispatchMessage(ref MSG lpMsg);
  [DllImport("user32.dll")] private static extern bool PostThreadMessage(uint idThread, uint Msg, IntPtr wParam, IntPtr lParam);
  [DllImport("kernel32.dll")] private static extern uint GetCurrentThreadId();
  [DllImport("kernel32.dll", CharSet = CharSet.Auto)] private static extern IntPtr GetModuleHandle(string lpModuleName);
  private static LowLevelMouseProc _mouseProc;
  private static IntPtr _hookId = IntPtr.Zero;
  private static Thread _hookThread;
  private static volatile uint _hookThreadId = 0;
  private static volatile bool _hookReady = false;
  private static volatile bool _physicalLeftDown = false;
  private static volatile bool _radialActive = false;
  private static volatile bool _skipNextJump = false;
  private static IntPtr _radialHwnd = IntPtr.Zero;
  private static IntPtr _savedGameHwnd = IntPtr.Zero;
  private static int _savedCurX = 0;
  private static int _savedCurY = 0;
  private static int _radialLastX = 0;
  private static int _radialLastY = 0;
  private static float _radialAimX = 0f;
  private static float _radialAimY = 0f;
  private static volatile int _radialWheelDelta = 0;
  public static void ForceForeground(IntPtr hWnd) {
    if (hWnd == IntPtr.Zero) return;
    IntPtr fg = GetForegroundWindow();
    if (fg == hWnd) return;
    uint dummy;
    uint fgTid = (fg != IntPtr.Zero) ? GetWindowThreadProcessId(fg, out dummy) : 0;
    uint myTid = GetCurrentThreadId();
    bool attached = false;
    try {
      if (fgTid != 0 && fgTid != myTid) { attached = AttachThreadInput(fgTid, myTid, true); }
      BringWindowToTop(hWnd);
      SetForegroundWindow(hWnd);
    } finally {
      if (attached) { AttachThreadInput(fgTid, myTid, false); }
    }
  }
  public static void EnterRadialMode(IntPtr radialHwnd, int cx, int cy) {
    IntPtr fg = GetForegroundWindow();
    _radialHwnd = radialHwnd;
    _savedGameHwnd = (fg != IntPtr.Zero && fg != radialHwnd) ? fg : IntPtr.Zero;
    POINT pt;
    if (GetCursorPos(out pt)) { _savedCurX = pt.x; _savedCurY = pt.y; } else { _savedCurX = cx; _savedCurY = cy; }
    ClipCursor(IntPtr.Zero);
    _radialAimX = 0f; _radialAimY = 0f;
    _radialWheelDelta = 0;
    _radialLastX = cx; _radialLastY = cy;
    _skipNextJump = true;
    _radialActive = true;
    SetCursorPos(cx, cy);
    ForceForeground(radialHwnd);
  }
  public static void ExitRadialMode() {
    if (!_radialActive) return;
    _radialActive = false;
    _skipNextJump = false;
    _radialAimX = 0f; _radialAimY = 0f;
    _radialWheelDelta = 0;
    IntPtr gameHwnd = _savedGameHwnd;
    _savedGameHwnd = IntPtr.Zero;
    _radialHwnd = IntPtr.Zero;
    SetCursorPos(_savedCurX, _savedCurY);
    if (gameHwnd != IntPtr.Zero) { ForceForeground(gameHwnd); }
  }
  public static bool IsRadialFocused() {
    return _radialHwnd != IntPtr.Zero && GetForegroundWindow() == _radialHwnd;
  }
  public static void KeepRadialCursorFree() {
    if (_radialActive && !IsRadialFocused()) { ClipCursor(IntPtr.Zero); }
  }
  public static void GetRadialHookAim(out float ax, out float ay) {
    ax = _radialAimX; ay = _radialAimY;
  }
  public static int ConsumeRadialWheelDelta() {
    int d = _radialWheelDelta; _radialWheelDelta = 0; return d;
  }
  private static IntPtr MouseHookCallback(int nCode, IntPtr wParam, IntPtr lParam) {
    if (nCode >= 0) {
      int msg = wParam.ToInt32();
      if (msg == WM_MOUSEWHEEL && _radialActive) {
        MSLLHOOKSTRUCT info = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));
        short wheelDelta = (short)((info.mouseData >> 16) & 0xFFFF);
        if (wheelDelta > 0) { _radialWheelDelta--; }
        else if (wheelDelta < 0) { _radialWheelDelta++; }
        return (IntPtr)1;
      } else if (msg == WM_MOUSEMOVE && _radialActive) {
        MSLLHOOKSTRUCT info = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));
        if ((info.flags & LLMHF_INJECTED) == 0) {
          if (_skipNextJump) {
            _radialLastX = info.pt.x; _radialLastY = info.pt.y;
            _skipNextJump = false;
          } else {
            int dx = info.pt.x - _radialLastX;
            int dy = info.pt.y - _radialLastY;
            _radialLastX = info.pt.x; _radialLastY = info.pt.y;
            if (Math.Abs(dx) < 220 && Math.Abs(dy) < 220) {
              float nx = _radialAimX + dx;
              float ny = _radialAimY + dy;
              float mag = (float)Math.Sqrt(nx * nx + ny * ny);
              if (mag > 264f) { nx = nx / mag * 264f; ny = ny / mag * 264f; }
              _radialAimX = nx; _radialAimY = ny;
            }
          }
          if (_savedGameHwnd != IntPtr.Zero && GetForegroundWindow() == _savedGameHwnd) {
            return (IntPtr)1;
          }
        }
      } else if (msg == WM_LBUTTONDOWN || msg == WM_LBUTTONUP) {
        MSLLHOOKSTRUCT info = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));
        if ((info.flags & LLMHF_INJECTED) == 0) {
          _physicalLeftDown = (msg == WM_LBUTTONDOWN);
        }
      }
    }
    return CallNextHookEx(_hookId, nCode, wParam, lParam);
  }
  public static void StartMouseHook() {
    if (_hookThread != null) return;
    _physicalLeftDown = (GetAsyncKeyState(0x01) & 0x8000) != 0;
    _mouseProc = MouseHookCallback;
    ManualResetEvent started = new ManualResetEvent(false);
    _hookThread = new Thread(() => {
      _hookThreadId = GetCurrentThreadId();
      _hookId = SetWindowsHookEx(WH_MOUSE_LL, _mouseProc, GetModuleHandle(null), 0);
      _hookReady = (_hookId != IntPtr.Zero);
      started.Set();
      if (_hookReady) {
        MSG msg;
        while (GetMessage(out msg, IntPtr.Zero, 0, 0) > 0) {
          TranslateMessage(ref msg);
          DispatchMessage(ref msg);
        }
        UnhookWindowsHookEx(_hookId);
        _hookId = IntPtr.Zero;
      }
      _hookReady = false;
    });
    _hookThread.IsBackground = true;
    _hookThread.Start();
    started.WaitOne(1000);
  }
  public static void StopMouseHook() {
    if (_hookThreadId != 0) { PostThreadMessage(_hookThreadId, WM_QUIT, IntPtr.Zero, IntPtr.Zero); }
    if (_hookThread != null) { _hookThread.Join(500); _hookThread = null; }
    _hookThreadId = 0; _hookReady = false;
  }
  public static void MakeClickThrough(IntPtr hWnd) {
    int ex = GetWindowLong(hWnd, -20);
    SetWindowLong(hWnd, -20, ex | 0x08000000 | 0x00000080 | 0x00000020 | 0x00000008);
  }
  public static void MoveRel(int dx, int dy) {
    mouse_event(0x0001, dx, dy, 0, UIntPtr.Zero);
  }
  public static void LeftDown() {
    mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
  }
  public static void LeftUp() {
    mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
  }
  public static bool IsDown(int vk) {
    if (vk == 0x01 && _hookReady) return _physicalLeftDown;
    return (GetAsyncKeyState(vk) & 0x8000) != 0;
  }
  private static int SkipJsonWs(string s, int i, int end) {
    while (i < end && (s[i] == ' ' || s[i] == '\t' || s[i] == '\r' || s[i] == '\n')) i++;
    return i;
  }
  private static int SkipJsonString(string s, int start, int end, out string decoded) {
    System.Text.StringBuilder sb = new System.Text.StringBuilder();
    int i = start + 1;
    while (i < end) {
      char c = s[i++];
      if (c == '\\' && i < end) {
        char e = s[i++];
        if (e == '"' || e == '\\' || e == '/') sb.Append(e);
        else if (e == 'b') sb.Append('\b');
        else if (e == 'f') sb.Append('\f');
        else if (e == 'n') sb.Append('\n');
        else if (e == 'r') sb.Append('\r');
        else if (e == 't') sb.Append('\t');
        else if (e == 'u' && i + 3 < end) {
          sb.Append((char)Convert.ToInt32(s.Substring(i, 4), 16));
          i += 4;
        } else { sb.Append(e); }
      } else if (c == '"') {
        decoded = sb.ToString();
        return i;
      } else {
        sb.Append(c);
      }
    }
    decoded = null;
    return -1;
  }
  private static int FindJsonValueEnd(string s, int start, int end) {
    int i = start;
    int depth = 0;
    while (i < end) {
      char c = s[i];
      if (c == '"') {
        string dummy;
        int next = SkipJsonString(s, i, end, out dummy);
        if (next < 0) return -1;
        i = next;
        continue;
      }
      if (c == '{' || c == '[') depth++;
      else if (c == '}' || c == ']') {
        if (depth == 0) return i;
        depth--;
      } else if (c == ',' && depth == 0) {
        return i;
      }
      i++;
    }
    return end;
  }
  private static string SetTopLevelJsonField(string obj, string key, string rawValue, bool preserveExisting, string insertAfterKey) {
    int len = obj.Length;
    int i = SkipJsonWs(obj, 0, len);
    if (i >= len || obj[i] != '{') return null;
    i = SkipJsonWs(obj, i + 1, len);
    int insertPos = -1;
    int closeBracePos = -1;
    while (i < len) {
      if (obj[i] == '}') { closeBracePos = i; break; }
      if (obj[i] != '"') return null;
      string curKey;
      int afterKey = SkipJsonString(obj, i, len, out curKey);
      if (afterKey < 0) return null;
      int colon = SkipJsonWs(obj, afterKey, len);
      if (colon >= len || obj[colon] != ':') return null;
      int valStart = SkipJsonWs(obj, colon + 1, len);
      int valEnd = FindJsonValueEnd(obj, valStart, len);
      if (valEnd < 0) return null;
      int trimEnd = valEnd;
      while (trimEnd > valStart && (obj[trimEnd - 1] == ' ' || obj[trimEnd - 1] == '\t' || obj[trimEnd - 1] == '\r' || obj[trimEnd - 1] == '\n')) trimEnd--;
      if (curKey == key) {
        if (preserveExisting) return obj;
        return obj.Substring(0, valStart) + rawValue + obj.Substring(trimEnd);
      }
      if (!string.IsNullOrEmpty(insertAfterKey) && curKey == insertAfterKey) {
        insertPos = trimEnd;
      }
      i = SkipJsonWs(obj, valEnd, len);
      if (i < len && obj[i] == ',') {
        i = SkipJsonWs(obj, i + 1, len);
        continue;
      }
      if (i < len && obj[i] == '}') { closeBracePos = i; break; }
      return null;
    }
    string propText = "\"" + key + "\":" + rawValue;
    if (insertPos >= 0) {
      return obj.Substring(0, insertPos) + "," + propText + obj.Substring(insertPos);
    }
    if (closeBracePos >= 0) {
      string prefix = (SkipJsonWs(obj, 1, closeBracePos) < closeBracePos) ? "," : "";
      return obj.Substring(0, closeBracePos) + prefix + propText + obj.Substring(closeBracePos);
    }
    return null;
  }
  public static string PatchPresetInPayloadJson(string json, int targetIdx, double newScale, double newSpeed, double origBaseSpeed, bool newAutoTap) {
    if (string.IsNullOrEmpty(json) || targetIdx < 0) return null;
    int len = json.Length;
    int i = SkipJsonWs(json, 0, len);
    if (i >= len || json[i] != '[') return null;
    i = SkipJsonWs(json, i + 1, len);
    int curIdx = 0;
    while (i < len && json[i] != ']') {
      if (json[i] != '{') return null;
      int objStart = i;
      int depth = 0;
      int objEnd = -1;
      while (i < len) {
        char c = json[i];
        if (c == '"') {
          string dummy;
          int next = SkipJsonString(json, i, len, out dummy);
          if (next < 0) return null;
          i = next;
          continue;
        }
        if (c == '{') depth++;
        else if (c == '}') {
          depth--;
          if (depth == 0) { objEnd = i; i++; break; }
        }
        i++;
      }
      if (objEnd < 0) return null;
      if (curIdx == targetIdx) {
        string origObj = json.Substring(objStart, objEnd - objStart + 1);
        double safeBase = (origBaseSpeed >= 0.05) ? origBaseSpeed : 0.6;
        string scaleStr = newScale.ToString("0.##", CultureInfo.InvariantCulture);
        string speedStr = newSpeed.ToString("0.##", CultureInfo.InvariantCulture);
        string baseStr = safeBase.ToString("0.####", CultureInfo.InvariantCulture);
        string tapStr = newAutoTap ? "true" : "false";
        string patched = SetTopLevelJsonField(origObj, "scale", scaleStr, false, "loop");
        if (patched == null) return null;
        patched = SetTopLevelJsonField(patched, "speed", speedStr, false, "scale");
        if (patched == null) return null;
        patched = SetTopLevelJsonField(patched, "baseSpeed", baseStr, true, "speed");
        if (patched == null) return null;
        patched = SetTopLevelJsonField(patched, "autoTap", tapStr, false, "baseSpeed");
        if (patched == null) return null;
        return json.Substring(0, objStart) + patched + json.Substring(objEnd + 1);
      }
      curIdx++;
      i = SkipJsonWs(json, i, len);
      if (i < len && json[i] == ',') {
        i = SkipJsonWs(json, i + 1, len);
      }
    }
    return null;
  }
}
"@
[VectorMapWin32]::BeginHighResTimer()
[VectorMapWin32]::StartMouseHook()

$payloadJson = '[{"name":"Bizon","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.35,"speed":1,"baseSpeed":0.95,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":65,"steps":[{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.352,"dy":0.35,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.012,"dy":0.404,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-0.766,"dy":1.316,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.48,"dy":2.248,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":-1.528,"dy":2.648,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":0.766,"dy":3.008,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":1.118,"dy":3.01,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":0.581,"dy":2.429,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":2.611,"dy":1.301,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.882,"dy":0.579,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.886,"dy":2.067,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":1.307,"dy":-0.362,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-1.67,"dy":1.118,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":-3.59,"dy":-0.362,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":2.246,"dy":0.548,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":0.77,"dy":0.169,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":-0.189,"dy":1.136,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":1.126,"dy":0.218,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.063,"dy":-0.22,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":2.246,"dy":-0.716,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":1.126,"dy":-0.408,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":0.583,"dy":-0.721,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":1.118,"dy":-0.404,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":0.159,"dy":0.603,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.515,"dy":1.106,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-0.947,"dy":-0.004,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-3.24,"dy":0.202,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":-0.243,"dy":0.41,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":0.69,"dy":-0.216,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":-1.913,"dy":0.156,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.414,"dy":-0.006,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":0.721,"dy":-0.889,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":-2.083,"dy":-0.06,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":0.393,"dy":0.002,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":-1.316,"dy":0.776,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":0.741,"dy":-0.031,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":1.882,"dy":-1.474,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.065,"dy":-0.564,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":2.67,"dy":-0.342,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":0.509,"dy":-0.041,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":-1.095,"dy":0.027,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":0.21,"dy":0.414,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.449,"dy":-0.408,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":1.145,"dy":-0.424,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.471,"dy":0.033,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":-2.987,"dy":1.297,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.014,"dy":0.255,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":0.908,"dy":-0.072,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":-0.183,"dy":-0.401,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":1.674,"dy":-0.459,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.09,"dy":0.535,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-2.32,"dy":0.299,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.459,"dy":0.387,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-3.208,"dy":-1.085,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":-0.939,"dy":0.924,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":1.13,"dy":0.57,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":1.505,"dy":0.004,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":-0.935,"dy":-0.574,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":-0.762,"dy":0.57,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555},{"dx":0,"dy":0,"ms":7.6555}]},{"name":"P90","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.4,"speed":1.1,"baseSpeed":0.6,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":51,"steps":[{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.019,"dy":0.055,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.009,"dy":0.123,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0.031,"dy":0.156,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":0,"dy":0.159,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.044,"dy":0.3,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.168,"dy":0.506,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.378,"dy":0.931,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.502,"dy":0.914,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-0.769,"dy":0.97,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-1.103,"dy":1.496,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":-0.236,"dy":1.317,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.446,"dy":1.08,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.807,"dy":1.543,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.373,"dy":1.348,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":0.073,"dy":1.074,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.683,"dy":0.578,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.984,"dy":0.226,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.778,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":-0.73,"dy":0.244,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.266,"dy":0.159,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.479,"dy":0.107,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":1.5,"dy":0.188,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":2.298,"dy":-0.053,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":0.452,"dy":-0.137,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-0.46,"dy":-0.024,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.228,"dy":0.019,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-1.849,"dy":-0.314,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.935,"dy":-0.013,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.061,"dy":0.314,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":-0.099,"dy":0.144,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":0.517,"dy":0.334,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":1.652,"dy":0.027,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":0.21,"dy":0.016,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-0.465,"dy":0.093,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-1.06,"dy":-0.139,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":-0.785,"dy":-0.087,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":0.216,"dy":0.217,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.403,"dy":-0.029,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":1.348,"dy":-0.341,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":0.984,"dy":-0.304,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.575,"dy":0.044,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":1.014,"dy":0.051,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.727,"dy":-0.033,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.714,"dy":-0.148,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.409,"dy":-0.12,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":0.065,"dy":0.068,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.229,"dy":0.157,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.128,"dy":0.077,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.237,"dy":0.084,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922},{"dx":-0.198,"dy":-0.079,"ms":7.8922}]},{"name":"MP7","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.3,"speed":0.85,"baseSpeed":0.6,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":31,"steps":[{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.213,"dy":0.235,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.376,"dy":0.692,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.631,"dy":1.383,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.819,"dy":1.759,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.878,"dy":2.956,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.756,"dy":1.885,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-0.814,"dy":1.509,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.084,"dy":1.444,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-1.301,"dy":0.754,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":-0.256,"dy":0.38,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":1.066,"dy":1.131,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":3.333,"dy":0.944,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":2.954,"dy":0,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":1.634,"dy":0.124,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":0.254,"dy":0.317,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.436,"dy":0.503,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.76,"dy":0.878,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.315,"dy":0.566,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":-0.125,"dy":0.629,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":0.125,"dy":0.251,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-0.566,"dy":0.125,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.578,"dy":-0.942,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-2.263,"dy":-1.383,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-1.131,"dy":-0.378,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.502,"dy":-0.061,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.315,"dy":-0.125,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.253,"dy":-0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.188,"dy":0.127,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.253,"dy":0.251,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051},{"dx":-0.249,"dy":0.124,"ms":8.2051}]},{"name":"AK47","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.5,"speed":0.7,"baseSpeed":0.8,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":30,"steps":[{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.035,"dy":1.616,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":-0.107,"dy":2.685,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":0.093,"dy":3.191,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":1.13,"dy":4.56,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.811,"dy":2.279,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":0.768,"dy":2.077,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-0.568,"dy":1.165,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-3.85,"dy":0.455,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-2.886,"dy":0.406,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.607,"dy":0.253,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-0.964,"dy":0.202,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-1.114,"dy":0,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":-0.71,"dy":-0.101,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":0.051,"dy":0.609,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":3.191,"dy":1.114,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":2.38,"dy":0.101,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":1.116,"dy":0.204,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":2.736,"dy":0.354,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.318,"dy":-0.15,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":1.418,"dy":-0.305,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":0.809,"dy":-0.154,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.562,"dy":0.406,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.198,"dy":0.204,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":-0.101,"dy":0.253,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.303,"dy":0.204,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":0.204,"dy":0.15,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-0.76,"dy":0.045,"ms":7.9545},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-4.283,"dy":-0.623,"ms":7.8125},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545},{"dx":-2.788,"dy":-1.165,"ms":7.9545}]},{"name":"FAMAS","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.3,"speed":0.6,"baseSpeed":0.6,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":26,"steps":[{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.484,"dy":0.966,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.482,"dy":1.208,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":-0.243,"dy":1.773,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.08,"dy":2.415,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":0.805,"dy":2.818,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":1.128,"dy":2.738,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":0.725,"dy":2.254,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-0.644,"dy":1.773,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-1.933,"dy":1.206,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-2.094,"dy":0.968,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":-1.126,"dy":0.644,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":0.484,"dy":0.725,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.011,"dy":0.482,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.578,"dy":0.404,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.497,"dy":0.161,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":2.011,"dy":0.08,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":1.289,"dy":0.243,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":0.08,"dy":0.401,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.046,"dy":0.323,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-1.369,"dy":0.241,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":-0.564,"dy":0,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":0.805,"dy":-0.484,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":1.773,"dy":-0.644,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":2.335,"dy":-1.206,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818},{"dx":0,"dy":0,"ms":8.1818}]},{"name":"M4A1-S","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.3,"speed":0.85,"baseSpeed":0.5,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":20,"steps":[{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.173,"dy":1.256,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.156,"dy":1.259,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.095,"dy":1.264,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":-0.041,"dy":1.267,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.025,"dy":1.268,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.161,"dy":1.256,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.361,"dy":1.214,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.649,"dy":1.082,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.867,"dy":0.925,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.426,"dy":0.927,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":0.117,"dy":0.987,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-0.745,"dy":0.638,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.01,"dy":0.133,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.019,"dy":0.032,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":0.028,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.02,"dy":-0.001,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-1.018,"dy":0.067,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.994,"dy":0.225,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8},{"dx":-0.978,"dy":0.294,"ms":8}]},{"name":"Galil","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.35,"speed":0.85,"baseSpeed":0.6,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":36,"steps":[{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.11,"dy":0.167,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.803,"dy":1.417,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.987,"dy":2.232,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.19,"dy":2.246,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.076,"dy":1.68,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.684,"dy":2.025,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":0.824,"dy":1.84,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-0.079,"dy":0.77,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.909,"dy":0.865,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-1.89,"dy":0.045,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-3.572,"dy":-0.811,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.199,"dy":-0.183,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-1.935,"dy":0.562,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.822,"dy":0.139,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":-0.593,"dy":0.088,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":0.035,"dy":0.201,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.081,"dy":0.858,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":1.144,"dy":0.311,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":2.94,"dy":0.551,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.984,"dy":-0.113,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.587,"dy":-0.265,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":1.236,"dy":-0.251,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.348,"dy":0.067,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":0.378,"dy":0.171,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.047,"dy":0.047,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.203,"dy":-0.109,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":1.023,"dy":-0.45,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-0.677,"dy":0.093,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.841,"dy":-0.132,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-2.065,"dy":-0.156,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.724,"dy":0.116,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-1.155,"dy":0.296,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.776,"dy":0.12,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-0.807,"dy":-0.284,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688},{"dx":-1.772,"dy":-0.951,"ms":7.9688}]},{"name":"DEAGLE","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.15,"speed":0.15,"baseSpeed":0.1,"autoTap":true,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":8,"steps":[{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.547,"dy":1.575,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":1.517,"dy":2.542,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.77,"dy":0.231,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-1.98,"dy":-0.636,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":-0.302,"dy":0.702,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.912,"dy":2.251,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357},{"dx":0.993,"dy":1.908,"ms":8.0357}]},{"name":"M4A4","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.4,"speed":0.8,"baseSpeed":0.8,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":31,"steps":[{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.035,"dy":1.427,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":-0.051,"dy":2.283,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":0,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.457,"dy":2.588,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":-0.146,"dy":2.639,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.009,"dy":2.991,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.521,"dy":1.523,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":1.826,"dy":0.71,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":0.721,"dy":0.356,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-0.618,"dy":1.013,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-2.436,"dy":0.964,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-3.807,"dy":-0.152,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-2.79,"dy":-0.502,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-1.978,"dy":-0.358,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":-0.966,"dy":0.202,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":0.002,"dy":0.607,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-0.255,"dy":0.051,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-1.165,"dy":-0.253,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":-0.457,"dy":0,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":1.013,"dy":0.457,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":3.807,"dy":0.71,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":1.418,"dy":0.202,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":2.335,"dy":-0.2,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":1.526,"dy":0.504,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.708,"dy":0.457,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.049,"dy":0.406,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.002,"dy":0.356,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.354,"dy":0.202,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.404,"dy":0.051,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818},{"dx":0.255,"dy":0,"ms":8.1818}]},{"name":"AUG","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.35,"speed":0.7,"baseSpeed":0.75,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":31,"steps":[{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":0.053,"dy":0.908,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.381,"dy":2.284,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":-0.436,"dy":3.046,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":0.279,"dy":2.614,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.027,"dy":3.646,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":1.363,"dy":2.284,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.976,"dy":1.687,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.491,"dy":0.653,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":0.109,"dy":0.925,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-1.312,"dy":0.761,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.321,"dy":0.164,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.326,"dy":0.219,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-0.436,"dy":0.109,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-1.142,"dy":0.053,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-2.014,"dy":-0.326,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-3.21,"dy":-0.544,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-1.797,"dy":-0.055,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":-0.157,"dy":0.326,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.049,"dy":0.162,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":0.598,"dy":0.109,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":1.849,"dy":0.215,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":3.265,"dy":0.383,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":1.034,"dy":0.272,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.489,"dy":0.109,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":0.872,"dy":-0.272,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":1.849,"dy":-0.489,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":2.231,"dy":-0.221,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":0.6,"dy":0.276,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.632,"dy":0.326,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778},{"dx":-1.415,"dy":0.379,"ms":7.7778}]},{"name":"SG 553","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.4,"speed":1,"baseSpeed":0.65,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":31,"steps":[{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.09,"dy":0.366,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.154,"dy":0.82,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.46,"dy":1.381,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.459,"dy":1.588,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.668,"dy":2.665,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.321,"dy":1.075,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.396,"dy":1.026,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.205,"dy":0.615,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.358,"dy":0.409,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.256,"dy":0.154,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.31,"dy":0.256,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.305,"dy":0.308,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.153,"dy":0.256,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.207,"dy":0.512,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-0.973,"dy":0.001,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-1.074,"dy":-0.769,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.872,"dy":-1.076,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":-0.256,"dy":-0.205,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":1.586,"dy":-0.051,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":2.152,"dy":-0.053,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":3.841,"dy":-0.409,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":1.844,"dy":-0.104,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.359,"dy":0.462,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.369,"dy":1.027,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.706,"dy":1.023,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":0.769,"dy":0.05,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":1.28,"dy":-0.46,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":0.359,"dy":-0.306,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.279,"dy":0.41,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586},{"dx":-1.332,"dy":0.307,"ms":8.0586}]},{"name":"UMP-45","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.4,"speed":0.7,"baseSpeed":0.6,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":26,"steps":[{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.178,"dy":0.789,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.305,"dy":1.613,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.57,"dy":2.446,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.653,"dy":2.137,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":-0.392,"dy":2.009,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.307,"dy":2.357,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.441,"dy":1.702,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":0.258,"dy":1.266,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":1.526,"dy":1.221,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":0.871,"dy":0.261,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":1.268,"dy":0.744,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.568,"dy":0.697,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.174,"dy":0.35,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.305,"dy":0.131,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.479,"dy":0.042,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.481,"dy":0.132,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":0.044,"dy":0.261,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.31,"dy":0.307,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-1.308,"dy":-0.087,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":-0.301,"dy":-0.218,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.913,"dy":-0.394,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.436,"dy":-0.174,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":0.045,"dy":-0.134,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.394,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769},{"dx":-0.348,"dy":-0.042,"ms":8.0769}]},{"name":"MAC-10","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.35,"speed":0.6,"baseSpeed":0.6,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":31,"steps":[{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.221,"dy":0.322,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.073,"dy":0.856,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":0.425,"dy":2.421,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.142,"dy":2.562,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.99,"dy":3.845,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":1.356,"dy":3.349,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.425,"dy":2.919,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":0.07,"dy":2.207,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":1.225,"dy":2.421,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.906,"dy":2.353,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":0.148,"dy":0.926,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.337,"dy":1.14,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-0.433,"dy":0.498,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-1.865,"dy":0.783,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-2.421,"dy":0.073,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-4.632,"dy":-1.004,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.495,"dy":-0.637,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-1.13,"dy":-0.214,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.79,"dy":0,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-0.06,"dy":0.216,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.437,"dy":0.138,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-1.21,"dy":-0.211,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":-0.923,"dy":-0.214,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":1.495,"dy":0.211,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.207,"dy":0.36,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.775,"dy":0.284,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":2.705,"dy":-0.294,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":1.633,"dy":-0.418,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.052,"dy":0.148,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333},{"dx":-1.288,"dy":0.136,"ms":8.3333}]},{"name":"TEC-9","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.2,"speed":0.15,"baseSpeed":0.15,"autoTap":true,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":19,"steps":[{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":1.397,"dy":2.153,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":0.368,"dy":2.494,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.22,"dy":2.236,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.759,"dy":1.872,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-1.837,"dy":1.795,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":-0.824,"dy":2.345,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":1.233,"dy":2.222,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":2.417,"dy":0.628,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.096,"dy":-1.019,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-2.36,"dy":-1.024,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":-1.954,"dy":-0.838,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":2.25,"dy":1.193,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":1.332,"dy":1.466,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.625,"dy":-0.616,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":-0.544,"dy":-0.13,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":1.89,"dy":1.075,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":2.556,"dy":0.151,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8},{"dx":1.554,"dy":-0.202,"ms":8}]},{"name":"MP9","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.45,"speed":0.7,"baseSpeed":0.6,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":31,"steps":[{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.029,"dy":0.41,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.072,"dy":1.932,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.07,"dy":2.29,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.591,"dy":2.788,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":0.195,"dy":2.645,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":-0.344,"dy":3.861,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":0.704,"dy":1.429,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":1.785,"dy":1.644,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":2.502,"dy":0.573,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":3.291,"dy":-0.213,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":1.785,"dy":-0.002,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":0.503,"dy":0.858,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-0.421,"dy":1.216,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-2.582,"dy":1.572,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-1.574,"dy":0.786,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.43,"dy":0.931,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-2.718,"dy":1.071,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-1.714,"dy":0.143,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.79,"dy":-0.5,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":-2.068,"dy":-0.713,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":0.566,"dy":-0.075,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.859,"dy":0.433,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":1.929,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":0.931,"dy":0.428,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-1.286,"dy":0,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-3.078,"dy":-0.713,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.785,"dy":-0.215,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-1.137,"dy":0.283,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":-0.292,"dy":0.217,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667},{"dx":0.713,"dy":0.5,"ms":8.1667}]},{"name":"Glock","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.1,"speed":0.05,"baseSpeed":0.1,"autoTap":true,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":21,"steps":[{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":-0.042,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.075,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.164,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.131,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.067,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0.066,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.033,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.23,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.131,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":-0.099,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":0.362,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.215,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947},{"dx":-0.148,"dy":0.632,"ms":7.8947}]},{"name":"USP-S","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.1,"speed":0.05,"baseSpeed":0.1,"autoTap":true,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":13,"steps":[{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":0.011,"dy":1.093,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":-0.037,"dy":0.555,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":0.025,"dy":0.363,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":-0.001,"dy":0.785,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":0.081,"dy":1.416,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.032,"dy":1.709,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.047,"dy":1.669,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":-0.001,"dy":1.412,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.013,"dy":0.895,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":0.004,"dy":0.961,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":-0.044,"dy":0.572,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952},{"dx":0.106,"dy":-0.635,"ms":8.0952}]},{"name":"CZ75A","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.45,"speed":0.15,"baseSpeed":0.05,"autoTap":true,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":13,"steps":[{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":0.209,"dy":0.019,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":-0.001,"dy":0.053,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":0.062,"dy":0.26,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.241,"dy":0.176,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.236,"dy":0.183,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.188,"dy":0.232,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.142,"dy":0.259,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.105,"dy":0.28,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.096,"dy":0.283,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.1,"dy":0.281,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.117,"dy":0.275,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8},{"dx":-0.035,"dy":0.1,"ms":8}]},{"name":"Dual Berettas","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.4,"speed":0.3,"baseSpeed":0.05,"autoTap":true,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":31,"steps":[{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.091,"dy":0.278,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.071,"dy":0.285,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.082,"dy":0.281,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.064,"dy":0.285,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.034,"dy":0.291,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.025,"dy":0.292,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":0.005,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.041,"dy":0.29,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.048,"dy":0.289,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":-0.035,"dy":0.291,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":0.001,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.011,"dy":0.293,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.028,"dy":0.292,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.037,"dy":0.291,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.054,"dy":0.288,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.103,"dy":0.273,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.154,"dy":0.223,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.191,"dy":-0.199,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.131,"dy":-0.243,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.062,"dy":0.128,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":-0.013,"dy":0.1,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":0.196,"dy":0.194,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.048,"dy":0.232,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.281,"dy":-0.033,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":-0.248,"dy":-0.147,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.186,"dy":-0.067,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.172,"dy":-0.122,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.126,"dy":0.167,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8},{"dx":0.043,"dy":-0.027,"ms":8}]},{"name":"M249","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.3,"speed":0.6,"baseSpeed":0.6,"autoTap":false,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":101,"steps":[{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.113,"dy":0.19,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.143,"dy":0.204,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.136,"dy":0.143,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.206,"dy":0.487,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.285,"dy":0.365,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.288,"dy":0.435,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.577,"dy":0.965,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.555,"dy":0.845,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-0.657,"dy":0.929,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-1.302,"dy":2.111,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":-0.725,"dy":1.823,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.091,"dy":1.028,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":0.906,"dy":1.821,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.395,"dy":1.456,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.257,"dy":0.892,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.703,"dy":1.137,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.574,"dy":1.119,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":1.01,"dy":1.076,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.938,"dy":1.443,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":0.17,"dy":1.141,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.634,"dy":0.63,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":-0.353,"dy":0.797,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.401,"dy":0.593,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.573,"dy":0.487,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.77,"dy":0.575,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":0.333,"dy":0.326,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-0.992,"dy":-0.14,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-2.516,"dy":-0.333,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.8,"dy":-0.199,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.11,"dy":0.192,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.968,"dy":0.059,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-1.531,"dy":-0.326,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":-0.652,"dy":-0.134,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.056,"dy":0.326,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":2.025,"dy":-0.052,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":0.754,"dy":-0.505,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.56,"dy":-0.337,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":1.778,"dy":-0.147,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":0.272,"dy":0.356,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-1.39,"dy":0.457,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.222,"dy":0.541,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-0.935,"dy":0.249,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":-1.807,"dy":0.122,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":0.396,"dy":0.195,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":2.226,"dy":0.541,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":-0.22,"dy":0.125,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":1.284,"dy":-0.496,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":2.122,"dy":-0.421,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.793,"dy":0.215,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-0.353,"dy":0.115,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-3.155,"dy":-0.369,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":-0.831,"dy":-0.58,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.558,"dy":0.032,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":1.567,"dy":-0.267,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":0.322,"dy":0.265,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":-0.442,"dy":0.125,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":2.391,"dy":-0.444,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":1.27,"dy":-0.19,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":-0.607,"dy":0.428,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.215,"dy":0.315,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":0.367,"dy":0.192,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-1.918,"dy":-0.802,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-5.442,"dy":-3.386,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-2.693,"dy":-1.732,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-1.384,"dy":-0.471,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":-0.523,"dy":-0.131,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":4.452,"dy":1.329,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.462,"dy":0.609,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":2.53,"dy":0.951,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":0.876,"dy":0.924,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.627,"dy":0.852,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":-0.387,"dy":0.929,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.566,"dy":0.405,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.67,"dy":0.254,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":0.568,"dy":0.267,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-0.206,"dy":0.016,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-1.157,"dy":-0.29,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-2.29,"dy":-0.353,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.608,"dy":-0.075,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.529,"dy":0.179,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.848,"dy":0.029,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-1.2,"dy":-0.02,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":-0.793,"dy":-0.054,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.224,"dy":0.048,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":0.768,"dy":-0.063,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":2.271,"dy":0,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":1.486,"dy":-0.12,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.156,"dy":-0.292,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.222,"dy":-0.159,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.478,"dy":-0.077,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":0.596,"dy":-0.084,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.3,"dy":-0.054,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":1.105,"dy":0.027,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.215,"dy":-0.308,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":0.052,"dy":0.496,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.005,"dy":0.063,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.718,"dy":0.405,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.387,"dy":-0.097,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.362,"dy":0.301,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8},{"dx":-0.156,"dy":0.159,"ms":8}]},{"name":"P250","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.1,"speed":0.05,"baseSpeed":0.1,"autoTap":true,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":14,"steps":[{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.045,"dy":0.791,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":-0.03,"dy":0.806,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.064,"dy":1.412,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.088,"dy":1.759,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":0.119,"dy":2.005,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.107,"dy":1.647,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.261,"dy":1.118,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":-0.201,"dy":0.858,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.045,"dy":0.913,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.038,"dy":0.784,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.042,"dy":0.54,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":0.334,"dy":-0.185,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947},{"dx":-0.15,"dy":-0.461,"ms":7.8947}]},{"name":"Five-SeveN","mode":"Dot Graph","vk":1,"keyLabel":"Left Click","behavior":"hold","loop":false,"scale":0.2,"speed":0.05,"baseSpeed":0.1,"autoTap":true,"tapIntervalMs":120,"tapHoldMs":25,"dotCount":21,"steps":[{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":0.197,"dy":0.098,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.06,"dy":0.342,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":-0.193,"dy":0.486,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":0.143,"dy":0.25,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.058,"dy":0.442,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":-0.086,"dy":0.505,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":0.046,"dy":0.473,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":-0.021,"dy":0.729,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.06,"dy":0.726,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":0.187,"dy":0.66,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.098,"dy":0.795,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.048,"dy":0.777,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":-0.005,"dy":0.772,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.036,"dy":0.819,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.02,"dy":0.765,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":0.006,"dy":0.751,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.014,"dy":0.769,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.094,"dy":0.734,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":-0.014,"dy":0.814,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947},{"dx":0.111,"dy":0.925,"ms":7.8947}]}]'
$parsedPresets = $payloadJson | ConvertFrom-Json
$presets = New-Object System.Collections.Generic.List[object]
if ($parsedPresets -is [System.Array]) {
  foreach ($item in $parsedPresets) { [void]$presets.Add($item) }
} elseif ($null -ne $parsedPresets) {
  [void]$presets.Add($parsedPresets)
}
$wheelsJson = '[{"name":"Rifles","indices":[3,8,5,4,6,9,10,19]},{"name":"SMGs","indices":[14,12,2,11,1,0]},{"name":"Pistols & More","indices":[7,13,15,16,17,18,20,21]}]'
$parsedWheels = $wheelsJson | ConvertFrom-Json
$radialWheels = New-Object System.Collections.Generic.List[object]
if ($parsedWheels -is [System.Array]) {
  foreach ($wItem in $parsedWheels) { [void]$radialWheels.Add($wItem) }
} elseif ($null -ne $parsedWheels) {
  [void]$radialWheels.Add($parsedWheels)
}
$radialWheelIdx = 0
$activeIdx = 18
$scale = [double]$presets[$activeIdx].scale
$speed = [double]$presets[$activeIdx].speed
if ($speed -lt 0.05) { $speed = 0.6 }
$scriptDir = Split-Path -Parent $env:VM_SELF
$editorPath = Join-Path $scriptDir 'VectorMap_Editor.html'
$prevPower = $false
$appEnabled = $true
$prevTapToggle = $false
$autoTapEnabled = [bool]$presets[$activeIdx].autoTap
$prevBracketL = $false
$prevBracketR = $false
$prevPlus = $false
$prevMinus = $false
$prevSpdUp = $false
$prevSpdDown = $false
$prevEditor = $false
$wasActive = $false
$prevTrigger = $false
$stepIdx = 0
$remX = 0.0
$remY = 0.0
$playSw = [System.Diagnostics.Stopwatch]::new()
$nextStepAtMs = 0.0
$hasHighRes = [VectorMapWin32]::HasHighResTimer()
$tapSw = [System.Diagnostics.Stopwatch]::new()
$tapIsDown = $false
$tapStarted = $false
$hudForm = $null
$hudLabel = $null
$hudHideAt = 0
$hudActive = $false

# Always-on-top click-through HUD popup banner on top of every screen
try {
  Add-Type -AssemblyName System.Windows.Forms,System.Drawing
  $hudForm = New-Object System.Windows.Forms.Form
  $hudForm.FormBorderStyle = 'None'
  $hudForm.StartPosition = 'Manual'
  $hudForm.TopMost = $true
  $hudForm.ShowInTaskbar = $false
  $hudForm.BackColor = [System.Drawing.Color]::FromArgb(14, 20, 31)
  $hudForm.Opacity = 0.92
  $hudForm.Size = New-Object System.Drawing.Size(340, 36)
  $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $hudForm.Location = New-Object System.Drawing.Point([int](($scr.Width - 340) / 2), 18)
  $hudLabel = New-Object System.Windows.Forms.Label
  $hudLabel.Dock = 'Fill'
  $hudLabel.TextAlign = 'MiddleCenter'
  $hudLabel.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
  $hudLabel.ForeColor = [System.Drawing.Color]::FromArgb(241, 245, 249)
  $hudForm.Controls.Add($hudLabel)
} catch {
  $hudForm = $null
}

function Show-HudPopup([string]$msg, [string]$color = 'sky') {
  if ($null -eq $hudForm -or $null -eq $hudLabel) { return }
  try {
    $hudLabel.Text = $msg
    if ($color -eq 'amber') {
      $hudLabel.ForeColor = [System.Drawing.Color]::FromArgb(252, 211, 77)
    } elseif ($color -eq 'green') {
      $hudLabel.ForeColor = [System.Drawing.Color]::FromArgb(110, 231, 183)
    } else {
      $hudLabel.ForeColor = [System.Drawing.Color]::FromArgb(125, 211, 252)
    }
    $hudForm.TopMost = $true
    if (-not $hudActive) {
      [VectorMapWin32]::MakeClickThrough($hudForm.Handle)
      [void][VectorMapWin32]::ShowWindow($hudForm.Handle, 4)
      $hudActive = $true
    }
    $hudHideAt = [Environment]::TickCount + 1800
    [System.Windows.Forms.Application]::DoEvents()
  } catch {}
}

# Dynamic GTA-style Radial Preset Menu (per-pixel alpha layered overlay + click-through dimmed backdrop)
$radialOpen = $false
$radialHovered = -1
$radialPrevAlt = $false
$radialBackdrop = $null
$radialForm = $null
$radialReady = $false
$radialLastDrawKey = ''
try {
  Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;
using System.Windows.Forms;
public class VectorMapRadialOverlay : Form {
  [StructLayout(LayoutKind.Sequential)] private struct Pt { public int X; public int Y; public Pt(int x, int y) { X = x; Y = y; } }
  [StructLayout(LayoutKind.Sequential)] private struct Sz { public int W; public int H; public Sz(int w, int h) { W = w; H = h; } }
  [StructLayout(LayoutKind.Sequential, Pack = 1)] private struct Blend { public byte Op; public byte Flags; public byte Alpha; public byte Format; }
  [DllImport("user32.dll", SetLastError = true)] private static extern bool UpdateLayeredWindow(IntPtr hwnd, IntPtr hdcDst, ref Pt pptDst, ref Sz psize, IntPtr hdcSrc, ref Pt pprSrc, int crKey, ref Blend pblend, int dwFlags);
  [DllImport("user32.dll")] private static extern IntPtr GetDC(IntPtr hWnd);
  [DllImport("user32.dll")] private static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
  [DllImport("gdi32.dll")] private static extern IntPtr CreateCompatibleDC(IntPtr hDC);
  [DllImport("gdi32.dll")] private static extern bool DeleteDC(IntPtr hdc);
  [DllImport("gdi32.dll")] private static extern IntPtr SelectObject(IntPtr hDC, IntPtr hObject);
  [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr hObject);
  public const int WheelSize = 620;
  public const float OuterR = 264f;
  public const float InnerR = 96f;
  public VectorMapRadialOverlay() {
    FormBorderStyle = FormBorderStyle.None;
    ShowInTaskbar = false;
    StartPosition = FormStartPosition.Manual;
    TopMost = true;
    Cursor = Cursors.Default;
    Size = new Size(WheelSize, WheelSize);
  }
  protected override CreateParams CreateParams {
    get {
      CreateParams cp = base.CreateParams;
      cp.ExStyle |= 0x00080000 | 0x00000080 | 0x00000008;
      return cp;
    }
  }
  protected override bool ShowWithoutActivation { get { return false; } }
  private static string TruncateLabel(string text, int maxChars) {
    if (string.IsNullOrEmpty(text)) return "";
    if (text.Length <= maxChars) return text;
    return text.Substring(0, Math.Max(2, maxChars - 1)) + "..";
  }
  public static float NormalizeLabelDeg(float angleDeg) {
    float norm = angleDeg % 360f;
    if (norm < 0f) norm += 360f;
    if (norm > 90f && norm <= 270f) return norm - 180f;
    if (norm > 270f) return norm - 360f;
    return norm;
  }
  public static int GetSliceIndex(double dx, double dy, int count, double deadzonePx) {
    if (count <= 0) return -1;
    if (Math.Sqrt(dx * dx + dy * dy) < deadzonePx) return -1;
    double deg = Math.Atan2(dy, dx) * (180.0 / Math.PI);
    double sliceDeg = 360.0 / count;
    double shifted = (deg + 90.0 + sliceDeg * 0.5) % 360.0;
    if (shifted < 0.0) shifted += 360.0;
    int idx = (int)Math.Floor(shifted / sliceDeg);
    if (idx < 0) return 0;
    if (idx >= count) return count - 1;
    return idx;
  }
  public void RenderWheel(string[] names, int activeIdx, int hoveredIdx, float aimDx, float aimDy, string previewMeta, float[] pathX, float[] pathY, string wheelTitle, int wheelIdx, int wheelTotal) {
    int count = (names == null) ? 0 : names.Length;
    double sliceDeg = (count > 0) ? (360.0 / count) : 360.0;
    float cx = WheelSize * 0.5f;
    float cy = WheelSize * 0.5f;
    RectangleF outerRect = new RectangleF(cx - OuterR, cy - OuterR, OuterR * 2f, OuterR * 2f);
    RectangleF innerRect = new RectangleF(cx - InnerR, cy - InnerR, InnerR * 2f, InnerR * 2f);
    using (Bitmap bmp = new Bitmap(WheelSize, WheelSize, PixelFormat.Format32bppArgb))
    using (Graphics g = Graphics.FromImage(bmp)) {
      g.SmoothingMode = SmoothingMode.AntiAlias;
      g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
      g.Clear(Color.Transparent);
      string wName = string.IsNullOrEmpty(wheelTitle) ? ("Wheel " + (wheelIdx + 1)) : wheelTitle;
      string hdr = (count > 0) ? string.Format("WHEEL {0}/{1}  -  {2}  ({3} slices  -  Scroll)", wheelIdx + 1, Math.Max(1, wheelTotal), wName, count) : string.Format("WHEEL {0}/{1}  -  {2}  (Empty  -  Scroll)", wheelIdx + 1, Math.Max(1, wheelTotal), wName);
      using (Font hdrFont = new Font("Segoe UI", 10f, FontStyle.Bold))
      using (SolidBrush hdrBg = new SolidBrush(Color.FromArgb(215, 11, 15, 23)))
      using (SolidBrush hdrFg = new SolidBrush(Color.FromArgb(226, 232, 240)))
      using (StringFormat sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
        SizeF hs = g.MeasureString(hdr, hdrFont);
        float hw = Math.Max(220f, hs.Width + 28f);
        RectangleF hRect = new RectangleF(cx - hw * 0.5f, 4f, hw, 24f);
        g.FillRectangle(hdrBg, hRect);
        g.DrawString(hdr, hdrFont, hdrFg, hRect, sfC);
      }
      if (wheelTotal > 1) {
        float dotGap = 14f;
        float startDotX = cx - ((wheelTotal - 1) * dotGap) * 0.5f;
        for (int wd = 0; wd < wheelTotal; wd++) {
          Color dCol = (wd == wheelIdx) ? Color.FromArgb(255, 56, 189, 248) : Color.FromArgb(145, 100, 116, 139);
          float dR = (wd == wheelIdx) ? 4f : 3f;
          using (SolidBrush db = new SolidBrush(dCol)) { g.FillEllipse(db, startDotX + wd * dotGap - dR, 35f - dR, dR * 2f, dR * 2f); }
        }
      }
      if (count == 0) {
        using (SolidBrush eFill = new SolidBrush(Color.FromArgb(228, 16, 21, 31)))
        using (Pen ePen = new Pen(Color.FromArgb(170, 51, 65, 85), 2f)) {
          g.FillEllipse(eFill, outerRect);
          g.DrawEllipse(ePen, outerRect);
        }
      }
      float fontSize = count <= 6 ? 11f : count <= 12 ? 9.5f : 8f;
      int maxChars = count <= 6 ? 16 : count <= 12 ? 14 : 11;
      using (Font lblFont = new Font("Segoe UI", fontSize, FontStyle.Bold))
      using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
        for (int i = 0; i < count; i++) {
          float midDeg = (float)(-90.0 + i * sliceDeg);
          float startDeg = (float)(midDeg - sliceDeg * 0.5);
          float sweepDeg = (float)sliceDeg;
          bool isHover = (i == hoveredIdx);
          bool isActive = (i == activeIdx);
          using (GraphicsPath gp = new GraphicsPath()) {
            if (count == 1) {
              gp.AddEllipse(outerRect);
              gp.AddEllipse(innerRect);
            } else {
              gp.AddArc(outerRect, startDeg, sweepDeg);
              gp.AddArc(innerRect, startDeg + sweepDeg, -sweepDeg);
              gp.CloseFigure();
            }
            Color fillCol = isHover ? Color.FromArgb(242, 20, 66, 98) : isActive ? Color.FromArgb(236, 22, 34, 52) : Color.FromArgb(228, 16, 21, 31);
            Color borderCol = isHover ? Color.FromArgb(255, 56, 189, 248) : isActive ? Color.FromArgb(220, 56, 189, 248) : Color.FromArgb(170, 44, 56, 76);
            using (SolidBrush br = new SolidBrush(fillCol)) { g.FillPath(br, gp); }
            using (Pen pn = new Pen(borderCol, isHover ? 2.4f : isActive ? 1.8f : 1.1f)) { g.DrawPath(pn, gp); }
          }
          if (isHover && count > 1) {
            using (Pen rim = new Pen(Color.FromArgb(255, 125, 211, 252), 4.0f)) { g.DrawArc(rim, outerRect, startDeg + 0.5f, Math.Max(1f, sweepDeg - 1f)); }
          }
          double rad = midDeg * Math.PI / 180.0;
          float labelR = count <= 6 ? (InnerR + OuterR) * 0.5f : InnerR + (OuterR - InnerR) * 0.54f;
          float lx = cx + (float)Math.Cos(rad) * labelR;
          float ly = cy + (float)Math.Sin(rad) * labelR;
          float rot = count <= 6 ? 0f : NormalizeLabelDeg(midDeg);
          GraphicsState gs = g.Save();
          g.TranslateTransform(lx, ly);
          if (Math.Abs(rot) > 0.01f) g.RotateTransform(rot);
          string txt = TruncateLabel(names[i], maxChars);
          Color txtCol = isHover ? Color.FromArgb(255, 248, 250, 252) : isActive ? Color.FromArgb(255, 125, 211, 252) : Color.FromArgb(235, 203, 213, 225);
          using (SolidBrush tb = new SolidBrush(txtCol)) { g.DrawString(txt, lblFont, tb, 0f, 0f, sf); }
          g.Restore(gs);
        }
      }
      // Inner center deadzone circle
      using (SolidBrush cFill = new SolidBrush(Color.FromArgb(244, 11, 15, 23)))
      using (Pen cRing = new Pen(hoveredIdx >= 0 ? Color.FromArgb(255, 56, 189, 248) : Color.FromArgb(200, 71, 85, 105), 2.2f)) {
        g.FillEllipse(cFill, innerRect);
        g.DrawEllipse(cRing, innerRect);
      }
      if (count == 0) {
        using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
        using (Font tagFont = new Font("Segoe UI", 8.5f, FontStyle.Bold))
        using (Font subFont = new Font("Segoe UI", 7.8f, FontStyle.Regular))
        using (SolidBrush muted = new SolidBrush(Color.FromArgb(220, 148, 163, 184))) {
          g.DrawString("EMPTY WHEEL", tagFont, muted, new RectangleF(cx - 84f, cy - 16f, 168f, 20f), sf);
          g.DrawString("Scroll to switch wheel", subFont, muted, new RectangleF(cx - 84f, cy + 8f, 168f, 18f), sf);
        }
      } else if (hoveredIdx >= 0 && hoveredIdx < count) {
        if (pathX != null && pathY != null && pathX.Length > 1 && pathX.Length == pathY.Length) {
          float minX = pathX[0], maxX = pathX[0], minY = pathY[0], maxY = pathY[0];
          for (int k = 1; k < pathX.Length; k++) {
            if (pathX[k] < minX) minX = pathX[k]; if (pathX[k] > maxX) maxX = pathX[k];
            if (pathY[k] < minY) minY = pathY[k]; if (pathY[k] > maxY) maxY = pathY[k];
          }
          float span = Math.Max(0.001f, Math.Max(maxX - minX, maxY - minY));
          float boxS = 54f;
          float ox = cx - ((minX + maxX) * 0.5f / span) * boxS;
          float oy = (cy - 22f) - ((minY + maxY) * 0.5f / span) * boxS;
          PointF[] poly = new PointF[pathX.Length];
          for (int k = 0; k < pathX.Length; k++) {
            poly[k] = new PointF(ox + (pathX[k] / span) * boxS, oy + (pathY[k] / span) * boxS);
          }
          using (Pen pLine = new Pen(Color.FromArgb(245, 56, 189, 248), 2.0f)) { pLine.LineJoin = LineJoin.Round; g.DrawLines(pLine, poly); }
          using (SolidBrush startDot = new SolidBrush(Color.FromArgb(255, 125, 211, 252))) { g.FillEllipse(startDot, poly[0].X - 2.6f, poly[0].Y - 2.6f, 5.2f, 5.2f); }
        }
        using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
        using (Font nameFont = new Font("Segoe UI", 10.5f, FontStyle.Bold))
        using (Font metaFont = new Font("Segoe UI", 8f, FontStyle.Regular))
        using (SolidBrush white = new SolidBrush(Color.FromArgb(255, 248, 250, 252)))
        using (SolidBrush sky = new SolidBrush(Color.FromArgb(255, 125, 211, 252))) {
          g.DrawString(TruncateLabel(names[hoveredIdx], 15), nameFont, white, new RectangleF(cx - 84f, cy + 14f, 168f, 22f), sf);
          g.DrawString(previewMeta ?? "", metaFont, sky, new RectangleF(cx - 84f, cy + 36f, 168f, 18f), sf);
        }
      } else {
        using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
        using (Font tagFont = new Font("Segoe UI", 8f, FontStyle.Bold))
        using (Font nameFont = new Font("Segoe UI", 10f, FontStyle.Bold))
        using (Font subFont = new Font("Segoe UI", 7.8f, FontStyle.Regular))
        using (SolidBrush muted = new SolidBrush(Color.FromArgb(220, 148, 163, 184)))
        using (SolidBrush white = new SolidBrush(Color.FromArgb(255, 241, 245, 249))) {
          g.DrawString("CANCEL", tagFont, muted, new RectangleF(cx - 80f, cy - 30f, 160f, 18f), sf);
          string curName = (activeIdx >= 0 && activeIdx < count) ? TruncateLabel(names[activeIdx], 15) : "";
          g.DrawString(curName, nameFont, white, new RectangleF(cx - 84f, cy - 10f, 168f, 22f), sf);
          g.DrawString("Inner deadzone", subFont, muted, new RectangleF(cx - 80f, cy + 14f, 160f, 18f), sf);
        }
      }
      double aimLen = Math.Sqrt(aimDx * aimDx + aimDy * aimDy);
      if (aimLen >= 8.0) {
        float ux = (float)(aimDx / aimLen); float uy = (float)(aimDy / aimLen);
        float dotR = Math.Min(OuterR - 4f, (float)aimLen);
        if (dotR < InnerR + 4f) dotR = InnerR + 4f;
        float dxP = cx + ux * dotR; float dyP = cy + uy * dotR;
        using (SolidBrush ab = new SolidBrush(Color.FromArgb(230, 125, 211, 252))) { g.FillEllipse(ab, dxP - 4f, dyP - 4f, 8f, 8f); }
      }
      string ftr = "Cursor active on wheel  -  Scroll: switch 1/2/3  -  Release Alt to return";
      using (Font ftrFont = new Font("Segoe UI", 8.5f, FontStyle.Regular))
      using (SolidBrush ftrBg = new SolidBrush(Color.FromArgb(195, 11, 15, 23)))
      using (SolidBrush ftrFg = new SolidBrush(Color.FromArgb(203, 213, 225)))
      using (StringFormat sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center }) {
        SizeF fs = g.MeasureString(ftr, ftrFont);
        float fw = fs.Width + 24f;
        RectangleF fRect = new RectangleF(cx - fw * 0.5f, WheelSize - 32f, fw, 24f);
        g.FillRectangle(ftrBg, fRect);
        g.DrawString(ftr, ftrFont, ftrFg, fRect, sfC);
      }
      IntPtr screenDc = GetDC(IntPtr.Zero);
      IntPtr memDc = CreateCompatibleDC(screenDc);
      IntPtr hBitmap = IntPtr.Zero;
      IntPtr oldBitmap = IntPtr.Zero;
      try {
        hBitmap = bmp.GetHbitmap(Color.FromArgb(0));
        oldBitmap = SelectObject(memDc, hBitmap);
        Sz sz = new Sz(WheelSize, WheelSize);
        Pt src = new Pt(0, 0);
        Pt dst = new Pt(Left, Top);
        Blend bl = new Blend { Op = 0, Flags = 0, Alpha = 255, Format = 1 };
        UpdateLayeredWindow(Handle, screenDc, ref dst, ref sz, memDc, ref src, 0, ref bl, 2);
      } finally {
        if (oldBitmap != IntPtr.Zero) SelectObject(memDc, oldBitmap);
        if (hBitmap != IntPtr.Zero) DeleteObject(hBitmap);
        DeleteDC(memDc);
        ReleaseDC(IntPtr.Zero, screenDc);
      }
    }
  }
}
"@
  $scrR = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $radialBackdrop = New-Object System.Windows.Forms.Form
  $radialBackdrop.FormBorderStyle = 'None'
  $radialBackdrop.ShowInTaskbar = $false
  $radialBackdrop.StartPosition = 'Manual'
  $radialBackdrop.TopMost = $true
  $radialBackdrop.BackColor = [System.Drawing.Color]::FromArgb(6, 9, 14)
  $radialBackdrop.Opacity = 0.58
  $radialBackdrop.Bounds = $scrR
  $radialForm = New-Object VectorMapRadialOverlay
  $radialForm.Location = New-Object System.Drawing.Point([int]($scrR.Left + ($scrR.Width - 620) / 2), [int]($scrR.Top + ($scrR.Height - 620) / 2))
  $radialReady = $true
} catch {
  $radialReady = $false
}

function Add-Preset($presetObj) {
  if ($null -eq $presetObj -or -not $presetObj.name) { return }
  $newIdx = $presets.Count
  [void]$presets.Add($presetObj)
  if ($radialWheels.Count -gt 0) {
    $list = New-Object System.Collections.Generic.List[int]
    foreach ($x in $radialWheels[0].indices) { [void]$list.Add([int]$x) }
    [void]$list.Add($newIdx)
    $radialWheels[0].indices = $list.ToArray()
  }
  $script:radialLastDrawKey = ''
}

function Remove-Preset([string]$nameOrId) {
  if ($presets.Count -le 1) { return $false }
  $rmIdx = -1
  for ($i = 0; $i -lt $presets.Count; $i++) {
    if ($presets[$i].name -eq $nameOrId) { $rmIdx = $i; break }
  }
  if ($rmIdx -lt 0) { return $false }
  $presets.RemoveAt($rmIdx)
  foreach ($w in $radialWheels) {
    $nextList = New-Object System.Collections.Generic.List[int]
    foreach ($idxVal in $w.indices) {
      $iv = [int]$idxVal
      if ($iv -eq $rmIdx) { continue }
      if ($iv -gt $rmIdx) { $iv-- }
      [void]$nextList.Add($iv)
    }
    $w.indices = $nextList.ToArray()
  }
  if ($script:activeIdx -ge $presets.Count) { $script:activeIdx = $presets.Count - 1 }
  $script:radialHovered = -1
  $script:radialLastDrawKey = ''
  return $true
}

function Update-RadialWheel([int]$hoveredIdx, [float]$aimDx, [float]$aimDy) {
  if (-not $radialReady -or $null -eq $radialForm) { return }
  $wCount = [Math]::Max(1, $radialWheels.Count)
  $wObj = $radialWheels[$radialWheelIdx]
  $wIndices = @($wObj.indices)
  $names = New-Object string[] $wIndices.Count
  $activeLocalIdx = -1
  for ($i = 0; $i -lt $wIndices.Count; $i++) {
    $gi = [int]$wIndices[$i]
    $names[$i] = [string]$presets[$gi].name
    if ($gi -eq $activeIdx) { $activeLocalIdx = $i }
  }
  $meta = ''
  $px = $null; $py = $null
  if ($hoveredIdx -ge 0 -and $hoveredIdx -lt $wIndices.Count) {
    $hp = $presets[[int]$wIndices[$hoveredIdx]]
    $meta = ("{0} dots  -  {1:0.00}x" -f $hp.dotCount, [double]$hp.speed)
    $stList = $hp.steps
    if ($null -ne $stList -and $stList.Count -gt 0) {
      $px = New-Object float[] ($stList.Count + 1)
      $py = New-Object float[] ($stList.Count + 1)
      $accX = 0.0; $accY = 0.0
      for ($k = 0; $k -lt $stList.Count; $k++) {
        $accX += [double]$stList[$k].dx; $accY += [double]$stList[$k].dy
        $px[$k + 1] = [float]$accX; $py[$k + 1] = [float]$accY
      }
    }
  }
  $radialForm.RenderWheel($names, $activeLocalIdx, $hoveredIdx, $aimDx, $aimDy, $meta, $px, $py, [string]$wObj.name, $radialWheelIdx, $wCount)
}

$script:editorSizeKb = 0
function Extract-OfflineEditor {
  try {
    $raw = [IO.File]::ReadAllText($env:VM_SELF)
    $edTag = '::#' + 'VM_EDITOR_GZB64' + '#'
    $edIdx = $raw.IndexOf($edTag)
    if ($edIdx -lt 0) { return (Test-Path -LiteralPath $editorPath) }
    $b64 = ($raw.Substring($edIdx + $edTag.Length) -replace '\s+', '')
    if (-not $b64) { return (Test-Path -LiteralPath $editorPath) }
    $gzBytes = [Convert]::FromBase64String($b64)
    $msIn = New-Object System.IO.MemoryStream(,$gzBytes)
    $gzip = New-Object System.IO.Compression.GZipStream($msIn, [System.IO.Compression.CompressionMode]::Decompress)
    $msOut = New-Object System.IO.MemoryStream
    $gzip.CopyTo($msOut)
    $gzip.Dispose()
    $msIn.Dispose()
    $newBytes = $msOut.ToArray()
    $msOut.Dispose()
    if (Test-Path -LiteralPath $editorPath) {
      $existing = Get-Item -LiteralPath $editorPath -Force
      if ($existing.IsReadOnly) { $existing.IsReadOnly = $false }
    }
    [IO.File]::WriteAllBytes($editorPath, $newBytes)
    $script:editorSizeKb = [int][Math]::Round($newBytes.Length / 1024.0)
    return $true
  } catch {
    Write-Host ("Could not extract offline editor: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
    return (Test-Path -LiteralPath $editorPath)
  }
}

function Open-OfflineEditor {
  if (-not (Extract-OfflineEditor)) {
    Write-Host "Offline editor file not found next to this .bat." -ForegroundColor Yellow
    Show-HudPopup "Offline Editor Not Found" "amber"
    return
  }
  Show-HudPopup "Opening Offline Editor..." "green"
  $ver = (Get-Item -LiteralPath $editorPath -Force).LastWriteTimeUtc.Ticks
  $uri = ([Uri]$editorPath).AbsoluteUri
  $appUri = "${uri}?v=$ver"
  $edgePaths = @(
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
  )
  foreach ($ep in $edgePaths) {
    if (Test-Path -LiteralPath $ep) {
      Start-Process -FilePath $ep -ArgumentList "--app=$appUri"
      return
    }
  }
  $chromePaths = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "$env:LocalAppData\Google\Chrome\Application\chrome.exe"
  )
  foreach ($cp in $chromePaths) {
    if (Test-Path -LiteralPath $cp) {
      Start-Process -FilePath $cp -ArgumentList "--app=$appUri"
      return
    }
  }
  Start-Process -FilePath $editorPath
}

$hasEditor = Extract-OfflineEditor

$script:lastSaveLabel = ''
function Save-ActivePresetToBat([int]$idx) {
  try {
    $batPath = $env:VM_SELF
    if (-not $batPath -or -not (Test-Path -LiteralPath $batPath)) { return $false }
    if ($idx -lt 0 -or $idx -ge $presets.Count) { return $false }
    $pObj = $presets[$idx]
    if ($null -eq $pObj.PSObject.Properties['baseSpeed']) {
      $origBs = [double]$pObj.speed
      if ($origBs -lt 0.05) { $origBs = 0.6 }
      $pObj | Add-Member -NotePropertyName 'baseSpeed' -NotePropertyValue $origBs -Force
    }
    $newScale = [Math]::Round([double]$script:scale, 2)
    $newSpeed = [Math]::Round([double]$script:speed, 2)
    $baseSpd = [double]$pObj.baseSpeed
    if ($baseSpd -lt 0.05) { $baseSpd = 0.6 }
    $newTap = [bool]$script:autoTapEnabled
    $pObj.scale = $newScale
    $pObj.speed = $newSpeed
    $pObj.autoTap = $newTap
    $rawBat = [System.IO.File]::ReadAllText($batPath, [System.Text.Encoding]::UTF8)
    $marker = [char]10 + '$payload' + 'Json = '''
    $mPos = $rawBat.IndexOf($marker, [System.StringComparison]::Ordinal)
    if ($mPos -lt 0) {
      $marker = '$payload' + 'Json = '''
      $mPos = $rawBat.IndexOf($marker, [System.StringComparison]::Ordinal)
    }
    if ($mPos -lt 0) { return $false }
    $jStart = $mPos + $marker.Length
    $jEnd = $rawBat.IndexOfAny([char[]]@([char]13, [char]10), $jStart)
    if ($jEnd -lt 0) { $jEnd = $rawBat.Length }
    if ($jEnd -le $jStart -or $rawBat[$jEnd - 1] -ne "'") { return $false }
    $oldEscJson = $rawBat.Substring($jStart, ($jEnd - 1) - $jStart)
    $oldJson = $oldEscJson.Replace("''", "'")
    $newJson = [VectorMapWin32]::PatchPresetInPayloadJson($oldJson, $idx, $newScale, $newSpeed, $baseSpd, $newTap)
    if ($null -eq $newJson) {
      $script:lastSaveLabel = "Save skipped (parse error)"
      return $false
    }
    if ($newJson -ne $oldJson) {
      $newEscJson = $newJson.Replace("'", "''")
      $updatedBat = $rawBat.Substring(0, $jStart) + $newEscJson + $rawBat.Substring($jEnd - 1)
      $tmpPath = "$batPath.vm_tmp"
      $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
      [System.IO.File]::WriteAllText($tmpPath, $updatedBat, $utf8NoBom)
      try {
        [System.IO.File]::Replace($tmpPath, $batPath, $null)
      } catch {
        [System.IO.File]::Copy($tmpPath, $batPath, $true)
        Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
      }
    }
    $script:lastSaveLabel = ("{0}  (size {1:N2}x, speed {2:N2}x)" -f $pObj.name, $newScale, $newSpeed)
    return $true
  } catch {
    $script:lastSaveLabel = ("Save failed: {0}" -f $_.Exception.Message)
    return $false
  }
}

function Show-Header {
  $p = $presets[$activeIdx]
  $Host.UI.RawUI.WindowTitle = "VectorMap - $($p.name)"
  Clear-Host
  Write-Host ("{0}  ({1}/{2})  |  {3}" -f $p.name, ($activeIdx + 1), $presets.Count, $p.mode) -ForegroundColor Cyan
  Write-Host "------------------------------------------------------------" -ForegroundColor DarkGray
  $stateTxt = if ($appEnabled) { "ON" } else { "OFF (PAUSED)" }
  $stateColor = if ($appEnabled) { "Green" } else { "Yellow" }
  Write-Host ("App status    : {0}   (press CapsLock to turn ON/OFF)" -f $stateTxt) -ForegroundColor $stateColor
  Write-Host ("Trigger key   : {0} (hold)" -f $p.keyLabel)
  Write-Host ("Overall size  : {0:N2}x   (press . / , to resize live)" -f $scale)
  Write-Host ("Playback speed: {0:N2}x   (press '' / ; to adjust live)" -f $speed)
$tapTxt = if ($autoTapEnabled) { "ON ({0}ms interval, {1}ms press)" -f $p.tapIntervalMs, $p.tapHoldMs } else { "OFF" }
  $tapColor = if ($autoTapEnabled) { "Cyan" } else { "DarkGray" }
  Write-Host ("Auto-tap LMB  : {0}   (press T to toggle)" -f $tapTxt) -ForegroundColor $tapColor
  Write-Host ("Switch preset : Z / X   (hold Alt for Wheel 1, scroll 1-3)")
  if ($hasEditor) {
    $edInfo = if ($script:editorSizeKb -gt 0) { "VectorMap_Editor.html - $($script:editorSizeKb) KB" } else { "VectorMap_Editor.html" }
    Write-Host ("Offline editor: P   ($edInfo)")
  }
  Write-Host ("Exit          : Home")
  if ($script:lastSaveLabel) {
    Write-Host ("Saved to .bat : {0}" -f $script:lastSaveLabel) -ForegroundColor Green
  }
  Write-Host ""
  Write-Host "Ready. Relative deltas keep your physical mouse working." -ForegroundColor Gray
}

function Release-AutoTap([bool]$sendUp = $true) {
  if ($script:tapIsDown -and $sendUp) {
    [VectorMapWin32]::LeftUp()
  }
  $script:tapIsDown = $false
  $script:tapStarted = $false
  $script:tapSw.Reset()
}

function Update-AutoTap($presetObj, [bool]$tapOn) {
  if (-not $tapOn) { return }
  $intMs = [double][Math]::Max(20, [Math]::Min(2000, [int]$presetObj.tapIntervalMs))
  $hldMs = [double][Math]::Max(5, [Math]::Min([Math]::Max(5, $intMs - 5), [int]$presetObj.tapHoldMs))
  if (-not $script:tapStarted) {
    $script:tapStarted = $true
    $script:tapSw.Restart()
    if ([int]$presetObj.vk -eq 1) {
      # Physical left click just started the hold
      $script:tapIsDown = $true
    } else {
      [VectorMapWin32]::LeftDown()
      $script:tapIsDown = $true
    }
    return
  }
  $el = $script:tapSw.Elapsed.TotalMilliseconds
  if ($script:tapIsDown -and $el -ge $hldMs) {
    [VectorMapWin32]::LeftUp()
    $script:tapIsDown = $false
  }
  if (-not $script:tapIsDown -and $el -ge $intMs) {
    $script:tapSw.Restart()
    [VectorMapWin32]::LeftDown()
    $script:tapIsDown = $true
  }
}

Show-Header
Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"

try {
while ($true) {
  if ($hudActive -and ([Environment]::TickCount - $hudHideAt) -ge 0) {
    $hudForm.Hide()
    $hudActive = $false
  }
  if ($hudActive) { [System.Windows.Forms.Application]::DoEvents() }

  if ([VectorMapWin32]::IsDown(36)) { break }

  $bL = [VectorMapWin32]::IsDown(90)
  $bR = [VectorMapWin32]::IsDown(88)
  if ($bL -and -not $prevBracketL) {
    Release-AutoTap $true
    $activeIdx = ($activeIdx - 1 + $presets.Count) % $presets.Count
    $scale = [double]$presets[$activeIdx].scale
    $speed = [double]$presets[$activeIdx].speed
    $autoTapEnabled = [bool]$presets[$activeIdx].autoTap
    $stepIdx = 0; $remX = 0.0; $remY = 0.0; $nextStepAtMs = 0.0; $playSw.Reset()
    Show-Header
    Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"
  }
  if ($bR -and -not $prevBracketR) {
    Release-AutoTap $true
    $activeIdx = ($activeIdx + 1) % $presets.Count
    $scale = [double]$presets[$activeIdx].scale
    $speed = [double]$presets[$activeIdx].speed
    $autoTapEnabled = [bool]$presets[$activeIdx].autoTap
    $stepIdx = 0; $remX = 0.0; $remY = 0.0; $nextStepAtMs = 0.0; $playSw.Reset()
    Show-Header
    Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"
  }
  $prevBracketL = $bL; $prevBracketR = $bR

  $p = $presets[$activeIdx]
  $pKey = [VectorMapWin32]::IsDown(190)
  $mKey = [VectorMapWin32]::IsDown(188)
  if ($pKey -and -not $prevPlus) {
    $scale = [Math]::Min(4.0, [Math]::Round($scale + 0.05, 2))
    [void](Save-ActivePresetToBat $activeIdx)
    Show-Header
    Show-HudPopup ("Size: {0:N2}x" -f $scale) "sky"
  }
  if ($mKey -and -not $prevMinus) {
    $scale = [Math]::Max(0.1, [Math]::Round($scale - 0.05, 2))
    [void](Save-ActivePresetToBat $activeIdx)
    Show-Header
    Show-HudPopup ("Size: {0:N2}x" -f $scale) "sky"
  }
  $prevPlus = $pKey; $prevMinus = $mKey

  $suKey = ($p.vk -ne 222) -and [VectorMapWin32]::IsDown(222)
  $sdKey = ($p.vk -ne 186) -and [VectorMapWin32]::IsDown(186)
  if ($suKey -and -not $prevSpdUp) {
    $speed = [Math]::Min(30.0, [Math]::Round($speed + 0.05, 2))
    [void](Save-ActivePresetToBat $activeIdx)
    Show-Header
    Show-HudPopup ("Speed: {0:N2}x" -f $speed) "sky"
  }
  if ($sdKey -and -not $prevSpdDown) {
    $speed = [Math]::Max(0.05, [Math]::Round($speed - 0.05, 2))
    [void](Save-ActivePresetToBat $activeIdx)
    Show-Header
    Show-HudPopup ("Speed: {0:N2}x" -f $speed) "sky"
  }
  $prevSpdUp = $suKey; $prevSpdDown = $sdKey

  $eKey = ($p.vk -ne 80) -and [VectorMapWin32]::IsDown(80)
  if ($eKey -and -not $prevEditor -and $hasEditor) {
    Open-OfflineEditor
  }
  $prevEditor = $eKey

  $pwKey = ($p.vk -ne 20) -and [VectorMapWin32]::IsDown(20)
  if ($pwKey -and -not $prevPower) {
    $appEnabled = -not $appEnabled
    if (-not $appEnabled) {
      Release-AutoTap $true
      $wasActive = $false; $stepIdx = 0; $remX = 0.0; $remY = 0.0; $nextStepAtMs = 0.0; $playSw.Reset()
      Show-HudPopup "App Functioning: OFF (Paused)" "amber"
    } else {
      Show-HudPopup ("App Functioning: ON - {0}" -f $p.name) "sky"
    }
    Show-Header
  }
  $prevPower = $pwKey

  $ttKey = ($p.vk -ne 84) -and [VectorMapWin32]::IsDown(84)
  if ($ttKey -and -not $prevTapToggle) {
    $autoTapEnabled = -not $autoTapEnabled
    [void](Save-ActivePresetToBat $activeIdx)
    if (-not $autoTapEnabled) {
      Release-AutoTap $true
      Show-HudPopup ("Repeated Clicks: OFF - {0}" -f $p.name) "amber"
    } else {
      Show-HudPopup ("Repeated Clicks: ON - {0}" -f $p.name) "sky"
    }
    Show-Header
  }
  $prevTapToggle = $ttKey

  # GTA-Style 3 Radial Preset Wheels: Hold Alt opens Wheel 1, scroll switches 1/2/3, release applies
  $altDown = $radialReady -and ($p.vk -ne 18) -and [VectorMapWin32]::IsDown(18)
  if ($altDown -and -not $radialPrevAlt -and -not [VectorMapWin32]::IsDown([int]$p.vk)) {
    $radialOpen = $true
    $radialWheelIdx = 0
    $radialHovered = -1
    $radialLastDrawKey = ''
    $scrNow = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $cxScr = [int]($scrNow.Left + $scrNow.Width * 0.5)
    $cyScr = [int]($scrNow.Top + $scrNow.Height * 0.5)
    [VectorMapWin32]::MakeClickThrough($radialBackdrop.Handle)
    [void][VectorMapWin32]::ShowWindow($radialBackdrop.Handle, 4)
    [void][VectorMapWin32]::ShowWindow($radialForm.Handle, 5)
    Update-RadialWheel -1 0 0
    [VectorMapWin32]::EnterRadialMode($radialForm.Handle, $cxScr, $cyScr)
    [System.Windows.Forms.Application]::DoEvents()
  }
  if ($radialOpen) {
    if ([VectorMapWin32]::IsDown(27)) {
      # Esc cancels without switching and returns cursor/focus to game
      $radialOpen = $false; $radialHovered = -1
      $radialForm.Hide(); $radialBackdrop.Hide()
      [VectorMapWin32]::ExitRadialMode()
      Show-HudPopup ("Kept: {0}" -f $presets[$activeIdx].name) "amber"
    } elseif ($altDown) {
      [VectorMapWin32]::KeepRadialCursorFree()
      $wd = [VectorMapWin32]::ConsumeRadialWheelDelta()
      if ($wd -ne 0 -and $radialWheels.Count -gt 1) {
        $wc = $radialWheels.Count
        $radialWheelIdx = (($radialWheelIdx + $wd) % $wc + $wc) % $wc
        $radialLastDrawKey = ''
      }
      $wIndices = @($radialWheels[$radialWheelIdx].indices)
      $scrNow = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
      $cxScr = $scrNow.Left + $scrNow.Width * 0.5
      $cyScr = $scrNow.Top + $scrNow.Height * 0.5
      [float]$sx = 0; [float]$sy = 0
      $useStick = [VectorMapWin32]::GetStick([ref]$sx, [ref]$sy)
      if ($useStick) {
        [float]$aimDx = $sx * 240.0; [float]$aimDy = $sy * 240.0
        $radialHovered = [VectorMapRadialOverlay]::GetSliceIndex([double]$sx, [double]$sy, $wIndices.Count, 0.28)
      } else {
        [int]$mx = 0; [int]$my = 0
        [VectorMapWin32]::GetMousePos([ref]$mx, [ref]$my)
        [float]$aimDx = $mx - $cxScr; [float]$aimDy = $my - $cyScr
        if (-not [VectorMapWin32]::IsRadialFocused() -and [Math]::Sqrt($aimDx * $aimDx + $aimDy * $aimDy) -lt 8.0) {
          [float]$hx = 0; [float]$hy = 0
          [VectorMapWin32]::GetRadialHookAim([ref]$hx, [ref]$hy)
          if ([Math]::Sqrt($hx * $hx + $hy * $hy) -ge 8.0) { $aimDx = $hx; $aimDy = $hy }
        }
        $radialHovered = [VectorMapRadialOverlay]::GetSliceIndex([double]$aimDx, [double]$aimDy, $wIndices.Count, 96.0)
      }
      $drawKey = ("{0}:{1}:{2}:{3}:{4}" -f $radialWheelIdx, $wIndices.Count, $activeIdx, $radialHovered, [int][Math]::Round([Math]::Atan2($aimDy, $aimDx) * 20))
      if ($drawKey -ne $radialLastDrawKey) {
        Update-RadialWheel $radialHovered $aimDx $aimDy
        $radialLastDrawKey = $drawKey
      }
      [System.Windows.Forms.Application]::DoEvents()
      $radialPrevAlt = $altDown
      Start-Sleep -Milliseconds 12
      continue
    } else {
      # Alt released: confirm highlighted preset from active wheel, then return cursor/focus to game
      $radialOpen = $false
      $radialForm.Hide(); $radialBackdrop.Hide()
      [VectorMapWin32]::ExitRadialMode()
      $wIndices = @($radialWheels[$radialWheelIdx].indices)
      if ($radialHovered -ge 0 -and $radialHovered -lt $wIndices.Count) {
        $chosenGlobal = [int]$wIndices[$radialHovered]
        if ($chosenGlobal -ge 0 -and $chosenGlobal -lt $presets.Count) {
          Release-AutoTap $true
          $activeIdx = $chosenGlobal
          $scale = [double]$presets[$activeIdx].scale
          $speed = [double]$presets[$activeIdx].speed
          $autoTapEnabled = [bool]$presets[$activeIdx].autoTap
          $stepIdx = 0; $remX = 0.0; $remY = 0.0; $nextStepAtMs = 0.0; $playSw.Reset()
          Show-Header
          Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"
        }
      } else {
        Show-HudPopup ("Kept: {0}" -f $presets[$activeIdx].name) "amber"
      }
      $radialHovered = -1
    }
  }
  $radialPrevAlt = $altDown

  $trigDown = [VectorMapWin32]::IsDown([int]$p.vk)
  $shouldRun = $false
  if ($appEnabled) {
    if ($trigDown -and -not $prevTrigger) {
      Show-HudPopup ("Active: {0}" -f $p.name) "sky"
      $script:tapStarted = $false
      $nextStepAtMs = 0.0
      $playSw.Restart()
    }
    $shouldRun = $trigDown
  }
  $prevTrigger = $trigDown

  if ($shouldRun) {
    $wasActive = $true
    Update-AutoTap $p $autoTapEnabled
    if ($stepIdx -lt $p.steps.Count) {
      if (-not $playSw.IsRunning) { $nextStepAtMs = 0.0; $playSw.Restart() }
      $st = $p.steps[$stepIdx]
      $remX += ([double]$st.dx * $scale)
      $remY += ([double]$st.dy * $scale)
      $ix = [int][Math]::Round($remX)
      $iy = [int][Math]::Round($remY)
      if ($ix -ne 0 -or $iy -ne 0) {
        [VectorMapWin32]::MoveRel($ix, $iy)
        $remX -= $ix
        $remY -= $iy
      }
      $stepIdx++
      $baseSpeed = if ($null -ne $p.PSObject.Properties['baseSpeed']) { [double]$p.baseSpeed } else { [double]$p.speed }; if ($baseSpeed -lt 0.05) { $baseSpeed = 0.6 }
      $targetMs = [Math]::Max(0.05, ([double]$st.ms * $baseSpeed) / $speed)
      $nextStepAtMs += $targetMs
      $elapsedNow = $playSw.Elapsed.TotalMilliseconds
      if (($elapsedNow - $nextStepAtMs) -gt 50.0) { $nextStepAtMs = $elapsedNow }
      while ($playSw.Elapsed.TotalMilliseconds -lt $nextStepAtMs) {
        if (-not [VectorMapWin32]::IsDown([int]$p.vk)) { break }
        Update-AutoTap $p $autoTapEnabled
        $remWait = $nextStepAtMs - $playSw.Elapsed.TotalMilliseconds
        if ($hasHighRes -and $remWait -gt 3.0) { [System.Threading.Thread]::Sleep(1) } else { [System.Threading.Thread]::SpinWait(150) }
      }
      if ($stepIdx -ge $p.steps.Count -and $p.loop) {
        $stepIdx = 0
        $remX = 0.0
        $remY = 0.0
        $nextStepAtMs = 0.0
        $playSw.Restart()
        Show-HudPopup ("Trace Reset - Continuing: {0}" -f $p.name) "sky"
      }
      continue
    } elseif ($autoTapEnabled) {
      Start-Sleep -Milliseconds 1
      continue
    }
  } elseif ($wasActive) {
    Release-AutoTap $true
    $wasActive = $false
    $stepIdx = 0
    $remX = 0.0
    $remY = 0.0
    $nextStepAtMs = 0.0
    $playSw.Reset()
    Show-HudPopup "Reset" "amber"
  }

  Start-Sleep -Milliseconds 10
}
} finally {
  Release-AutoTap $true
  [VectorMapWin32]::ExitRadialMode()
  [VectorMapWin32]::StopMouseHook()
  [VectorMapWin32]::EndHighResTimer()
  if ($null -ne $radialForm) { $radialForm.Close(); $radialForm.Dispose() }
  if ($null -ne $radialBackdrop) { $radialBackdrop.Close(); $radialBackdrop.Dispose() }
  if ($null -ne $hudForm) { $hudForm.Close(); $hudForm.Dispose() }
}
Write-Host "VectorMap stopped." -ForegroundColor Gray
::#VM_PS1_END#
::#VM_EDITOR_GZB64#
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
