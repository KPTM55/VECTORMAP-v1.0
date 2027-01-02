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
    _radialAimX = 0f; _radialAimY = 0f;
    _radialWheelDelta = 0;
    _radialLastX = cx; _radialLastY = cy;
    _skipNextJump = true;
    _radialActive = true;
    ClipCursor(IntPtr.Zero);
    ForceForeground(radialHwnd);
    SetCursorPos(cx, cy);
    POINT checkPt;
    if (GetCursorPos(out checkPt) && (Math.Abs(checkPt.x - cx) > 2 || Math.Abs(checkPt.y - cy) > 2)) {
      ClipCursor(IntPtr.Zero);
      SetCursorPos(cx, cy);
    }
    _radialLastX = cx; _radialLastY = cy;
    _skipNextJump = true;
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
$wheelsJson = '[{"name":"CT Rifles","openKey":"Digit1","key":"1","vk":49,"indices":[8,9,5,4]},{"name":"SMGs","openKey":"Digit2","key":"2","vk":50,"indices":[0,1,2,11,12]},{"name":"Pistols","openKey":"Digit3","key":"3","vk":51,"indices":[7,15,17,18,20,21]},{"name":"T Rifles","openKey":"Digit4","key":"4","vk":52,"indices":[3,6,10]},{"name":"SMGs (No MP5/9)","openKey":"Digit5","key":"5","vk":53,"indices":[0,1,2,11,12]},{"name":"Pistols (No 5-7/G)","openKey":"Digit6","key":"6","vk":54,"indices":[7,13,16,17,18,20]},{"name":"Alt Rifles","openKey":"Alt","key":"Alt","vk":18,"indices":[3,8,5,4,6,9,10,19]}]'
$parsedWheels = $wheelsJson | ConvertFrom-Json
$radialWheels = New-Object System.Collections.Generic.List[object]
if ($parsedWheels -is [System.Array]) {
  foreach ($wItem in $parsedWheels) { [void]$radialWheels.Add($wItem) }
} elseif ($null -ne $parsedWheels) {
  [void]$radialWheels.Add($parsedWheels)
}
$radialWheelIdx = 0
$radialTriggerVk = 18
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

# Dynamic GTA-style 7 Radial Preset Menus (cached smooth per-pixel alpha overlay + click-through dimmed backdrop)
$radialOpen = $false
$radialHovered = -1
$radialPrevAlt = $false
$radialPrevWheelKeys = New-Object bool[] ([Math]::Max(1, $radialWheels.Count))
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
  private Bitmap _cacheBmp;
  private Bitmap _frameBmp;
  private Graphics _frameGfx;
  private string _cacheKey = "";
  private float _smoothAimX = 0f;
  private float _smoothAimY = 0f;
  private bool _smoothInitialized = false;
  private Font _hdrFont;
  private Font _ftrFont;
  private Font _tabFont;
  private Font _tagFont;
  private Font _nameFont;
  private Font _metaFont;
  private Font _subFont;
  private StringFormat _sfCenter;
  public VectorMapRadialOverlay() {
    FormBorderStyle = FormBorderStyle.None;
    ShowInTaskbar = false;
    StartPosition = FormStartPosition.Manual;
    TopMost = true;
    Cursor = Cursors.Default;
    Size = new Size(WheelSize, WheelSize);
    _cacheBmp = new Bitmap(WheelSize, WheelSize, PixelFormat.Format32bppArgb);
    _frameBmp = new Bitmap(WheelSize, WheelSize, PixelFormat.Format32bppArgb);
    _frameGfx = Graphics.FromImage(_frameBmp);
    _frameGfx.SmoothingMode = SmoothingMode.AntiAlias;
    _frameGfx.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
    _frameGfx.CompositingQuality = CompositingQuality.HighSpeed;
    _hdrFont = new Font("Segoe UI", 9.5f, FontStyle.Bold);
    _ftrFont = new Font("Segoe UI", 8.2f, FontStyle.Regular);
    _tabFont = new Font("Segoe UI", 8f, FontStyle.Bold);
    _tagFont = new Font("Segoe UI", 8f, FontStyle.Bold);
    _nameFont = new Font("Segoe UI", 10.5f, FontStyle.Bold);
    _metaFont = new Font("Segoe UI", 8f, FontStyle.Regular);
    _subFont = new Font("Segoe UI", 7.8f, FontStyle.Regular);
    _sfCenter = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
  }
  protected override void Dispose(bool disposing) {
    if (disposing) {
      if (_frameGfx != null) { _frameGfx.Dispose(); _frameGfx = null; }
      if (_frameBmp != null) { _frameBmp.Dispose(); _frameBmp = null; }
      if (_cacheBmp != null) { _cacheBmp.Dispose(); _cacheBmp = null; }
      if (_hdrFont != null) { _hdrFont.Dispose(); _hdrFont = null; }
      if (_ftrFont != null) { _ftrFont.Dispose(); _ftrFont = null; }
      if (_tabFont != null) { _tabFont.Dispose(); _tabFont = null; }
      if (_tagFont != null) { _tagFont.Dispose(); _tagFont = null; }
      if (_nameFont != null) { _nameFont.Dispose(); _nameFont = null; }
      if (_metaFont != null) { _metaFont.Dispose(); _metaFont = null; }
      if (_subFont != null) { _subFont.Dispose(); _subFont = null; }
      if (_sfCenter != null) { _sfCenter.Dispose(); _sfCenter = null; }
    }
    base.Dispose(disposing);
  }
  public void ResetSmoothAim() {
    _smoothAimX = 0f;
    _smoothAimY = 0f;
    _smoothInitialized = false;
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
  private void RebuildWheelCache(string[] names, int activeIdx, int hoveredIdx, string wheelTitle, int wheelIdx, int wheelTotal, string[] wheelKeys) {
    int count = (names == null) ? 0 : names.Length;
    double sliceDeg = (count > 0) ? (360.0 / count) : 360.0;
    float cx = WheelSize * 0.5f;
    float cy = WheelSize * 0.5f;
    RectangleF outerRect = new RectangleF(cx - OuterR, cy - OuterR, OuterR * 2f, OuterR * 2f);
    RectangleF innerRect = new RectangleF(cx - InnerR, cy - InnerR, InnerR * 2f, InnerR * 2f);
    using (Graphics g = Graphics.FromImage(_cacheBmp)) {
      g.SmoothingMode = SmoothingMode.AntiAlias;
      g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
      g.Clear(Color.Transparent);
      string wName = string.IsNullOrEmpty(wheelTitle) ? ("Wheel " + (wheelIdx + 1)) : wheelTitle;
      string curKey = (wheelKeys != null && wheelIdx >= 0 && wheelIdx < wheelKeys.Length) ? wheelKeys[wheelIdx] : "";
      string keyTag = string.IsNullOrEmpty(curKey) ? "" : (" [" + curKey + "]");
      string hdr = (count > 0) ? string.Format("WHEEL {0}/{1}{2}  -  {3}  ({4} slices)", wheelIdx + 1, Math.Max(1, wheelTotal), keyTag, wName, count) : string.Format("WHEEL {0}/{1}{2}  -  {3}  (Empty)", wheelIdx + 1, Math.Max(1, wheelTotal), keyTag, wName);
      using (SolidBrush hdrBg = new SolidBrush(Color.FromArgb(222, 11, 15, 23)))
      using (SolidBrush hdrFg = new SolidBrush(Color.FromArgb(236, 242, 250))) {
        SizeF hs = g.MeasureString(hdr, _hdrFont);
        float hw = Math.Max(230f, hs.Width + 28f);
        RectangleF hRect = new RectangleF(cx - hw * 0.5f, 2f, hw, 22f);
        g.FillRectangle(hdrBg, hRect);
        g.DrawString(hdr, _hdrFont, hdrFg, hRect, _sfCenter);
      }
      if (wheelTotal > 1) {
        float pillGap = 6f;
        float totalW = 0f;
        float[] pillWs = new float[wheelTotal];
        for (int wd = 0; wd < wheelTotal; wd++) {
          string kLbl = (wheelKeys != null && wd < wheelKeys.Length && !string.IsNullOrEmpty(wheelKeys[wd])) ? wheelKeys[wd] : (wd + 1).ToString();
          pillWs[wd] = Math.Max(22f, kLbl.Length * 7.5f + 12f);
          totalW += pillWs[wd];
        }
        totalW += pillGap * (wheelTotal - 1);
        float pxCur = cx - totalW * 0.5f;
        for (int wd = 0; wd < wheelTotal; wd++) {
          string kLbl = (wheelKeys != null && wd < wheelKeys.Length && !string.IsNullOrEmpty(wheelKeys[wd])) ? wheelKeys[wd] : (wd + 1).ToString();
          bool isW = (wd == wheelIdx);
          RectangleF pRect = new RectangleF(pxCur, 28f, pillWs[wd], 18f);
          using (SolidBrush pb = new SolidBrush(isW ? Color.FromArgb(240, 14, 116, 168) : Color.FromArgb(190, 15, 22, 34)))
          using (Pen pp = new Pen(isW ? Color.FromArgb(255, 125, 211, 252) : Color.FromArgb(160, 51, 65, 85), 1f))
          using (SolidBrush pf = new SolidBrush(isW ? Color.FromArgb(255, 248, 250, 252) : Color.FromArgb(210, 148, 163, 184))) {
            g.FillRectangle(pb, pRect);
            g.DrawRectangle(pp, pRect.X, pRect.Y, pRect.Width, pRect.Height);
            g.DrawString(kLbl, _tabFont, pf, pRect, _sfCenter);
          }
          pxCur += pillWs[wd] + pillGap;
        }
      }
      if (count == 0) {
        using (SolidBrush eFill = new SolidBrush(Color.FromArgb(230, 16, 21, 31)))
        using (Pen ePen = new Pen(Color.FromArgb(175, 51, 65, 85), 2f)) {
          g.FillEllipse(eFill, outerRect);
          g.DrawEllipse(ePen, outerRect);
        }
      }
      float fontSize = count <= 4 ? 12f : count <= 6 ? 11f : count <= 12 ? 9.5f : 8f;
      int maxChars = count <= 6 ? 16 : count <= 12 ? 14 : 11;
      using (Font lblFont = new Font("Segoe UI", fontSize, FontStyle.Bold)) {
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
            Color fillCol = isHover ? Color.FromArgb(244, 22, 72, 108) : isActive ? Color.FromArgb(238, 22, 34, 52) : Color.FromArgb(230, 16, 21, 31);
            Color borderCol = isHover ? Color.FromArgb(255, 56, 189, 248) : isActive ? Color.FromArgb(220, 56, 189, 248) : Color.FromArgb(170, 44, 56, 76);
            using (SolidBrush br = new SolidBrush(fillCol)) { g.FillPath(br, gp); }
            using (Pen pn = new Pen(borderCol, isHover ? 2.5f : isActive ? 1.8f : 1.1f)) { g.DrawPath(pn, gp); }
          }
          if (isHover && count > 1) {
            using (Pen rim = new Pen(Color.FromArgb(255, 125, 211, 252), 4.2f)) { g.DrawArc(rim, outerRect, startDeg + 0.4f, Math.Max(1f, sweepDeg - 0.8f)); }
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
          using (SolidBrush tb = new SolidBrush(txtCol)) { g.DrawString(txt, lblFont, tb, 0f, 0f, _sfCenter); }
          g.Restore(gs);
        }
      }
      using (SolidBrush cFill = new SolidBrush(Color.FromArgb(246, 11, 15, 23)))
      using (Pen cRing = new Pen(hoveredIdx >= 0 ? Color.FromArgb(255, 56, 189, 248) : Color.FromArgb(200, 71, 85, 105), 2.2f)) {
        g.FillEllipse(cFill, innerRect);
        g.DrawEllipse(cRing, innerRect);
      }
      string ftr = "Cursor active on wheel  -  Keys 1-6/Alt or Scroll  -  Release key to apply";
      using (SolidBrush ftrBg = new SolidBrush(Color.FromArgb(205, 11, 15, 23)))
      using (SolidBrush ftrFg = new SolidBrush(Color.FromArgb(203, 213, 225))) {
        SizeF fs = g.MeasureString(ftr, _ftrFont);
        float fw = fs.Width + 24f;
        RectangleF fRect = new RectangleF(cx - fw * 0.5f, WheelSize - 28f, fw, 22f);
        g.FillRectangle(ftrBg, fRect);
        g.DrawString(ftr, _ftrFont, ftrFg, fRect, _sfCenter);
      }
    }
  }
  public void RenderWheel(string[] names, int activeIdx, int hoveredIdx, float aimDx, float aimDy, string previewMeta, float[] pathX, float[] pathY, string wheelTitle, int wheelIdx, int wheelTotal, string[] wheelKeys) {
    int count = (names == null) ? 0 : names.Length;
    float cx = WheelSize * 0.5f;
    float cy = WheelSize * 0.5f;
    string nextKey = wheelIdx + "|" + wheelTotal + "|" + activeIdx + "|" + hoveredIdx + "|" + count + "|" + (wheelTitle ?? "");
    if (nextKey != _cacheKey) {
      RebuildWheelCache(names, activeIdx, hoveredIdx, wheelTitle, wheelIdx, wheelTotal, wheelKeys);
      _cacheKey = nextKey;
    }
    if (!_smoothInitialized) {
      _smoothAimX = aimDx; _smoothAimY = aimDy;
      _smoothInitialized = true;
    } else {
      _smoothAimX += (aimDx - _smoothAimX) * 0.45f;
      _smoothAimY += (aimDy - _smoothAimY) * 0.45f;
    }
    _frameGfx.CompositingMode = CompositingMode.SourceCopy;
    _frameGfx.DrawImageUnscaled(_cacheBmp, 0, 0);
    _frameGfx.CompositingMode = CompositingMode.SourceOver;
    if (count == 0) {
      using (SolidBrush muted = new SolidBrush(Color.FromArgb(220, 148, 163, 184))) {
        _frameGfx.DrawString("EMPTY WHEEL", _tagFont, muted, new RectangleF(cx - 84f, cy - 16f, 168f, 20f), _sfCenter);
        _frameGfx.DrawString("Press 1-6/Alt or scroll", _subFont, muted, new RectangleF(cx - 84f, cy + 8f, 168f, 18f), _sfCenter);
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
        using (Pen pLine = new Pen(Color.FromArgb(245, 56, 189, 248), 2.0f)) { pLine.LineJoin = LineJoin.Round; _frameGfx.DrawLines(pLine, poly); }
        using (SolidBrush startDot = new SolidBrush(Color.FromArgb(255, 125, 211, 252))) { _frameGfx.FillEllipse(startDot, poly[0].X - 2.6f, poly[0].Y - 2.6f, 5.2f, 5.2f); }
      }
      using (SolidBrush white = new SolidBrush(Color.FromArgb(255, 248, 250, 252)))
      using (SolidBrush sky = new SolidBrush(Color.FromArgb(255, 125, 211, 252))) {
        _frameGfx.DrawString(TruncateLabel(names[hoveredIdx], 15), _nameFont, white, new RectangleF(cx - 84f, cy + 14f, 168f, 22f), _sfCenter);
        _frameGfx.DrawString(previewMeta ?? "", _metaFont, sky, new RectangleF(cx - 84f, cy + 36f, 168f, 18f), _sfCenter);
      }
    } else {
      using (SolidBrush muted = new SolidBrush(Color.FromArgb(220, 148, 163, 184)))
      using (SolidBrush white = new SolidBrush(Color.FromArgb(255, 241, 245, 249))) {
        _frameGfx.DrawString("CANCEL", _tagFont, muted, new RectangleF(cx - 80f, cy - 30f, 160f, 18f), _sfCenter);
        string curName = (activeIdx >= 0 && activeIdx < count) ? TruncateLabel(names[activeIdx], 15) : "";
        _frameGfx.DrawString(curName, _nameFont, white, new RectangleF(cx - 84f, cy - 10f, 168f, 22f), _sfCenter);
        _frameGfx.DrawString("Inner deadzone", _subFont, muted, new RectangleF(cx - 80f, cy + 14f, 160f, 18f), _sfCenter);
      }
    }
    double aimLen = Math.Sqrt(_smoothAimX * _smoothAimX + _smoothAimY * _smoothAimY);
    if (aimLen >= 6.0) {
      float ux = (float)(_smoothAimX / aimLen); float uy = (float)(_smoothAimY / aimLen);
      float dotR = Math.Min(OuterR - 4f, (float)aimLen);
      if (dotR < InnerR + 4f) dotR = InnerR + 4f;
      float dxP = cx + ux * dotR; float dyP = cy + uy * dotR;
      using (Pen guide = new Pen(hoveredIdx >= 0 ? Color.FromArgb(140, 125, 211, 252) : Color.FromArgb(85, 148, 163, 184), 1.5f)) {
        _frameGfx.DrawLine(guide, cx + ux * InnerR, cy + uy * InnerR, dxP, dyP);
      }
      using (SolidBrush ab = new SolidBrush(hoveredIdx >= 0 ? Color.FromArgb(245, 125, 211, 252) : Color.FromArgb(200, 148, 163, 184))) {
        _frameGfx.FillEllipse(ab, dxP - 4.5f, dyP - 4.5f, 9f, 9f);
      }
    }
    IntPtr screenDc = GetDC(IntPtr.Zero);
    IntPtr memDc = CreateCompatibleDC(screenDc);
    IntPtr hBitmap = IntPtr.Zero;
    IntPtr oldBitmap = IntPtr.Zero;
    try {
      hBitmap = _frameBmp.GetHbitmap(Color.FromArgb(0));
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
    $altWIdx = $radialWheels.Count - 1
    $list = New-Object System.Collections.Generic.List[int]
    foreach ($x in $radialWheels[$altWIdx].indices) { [void]$list.Add([int]$x) }
    [void]$list.Add($newIdx)
    $radialWheels[$altWIdx].indices = $list.ToArray()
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
  $wKeys = New-Object string[] $wCount
  for ($wi = 0; $wi -lt $wCount; $wi++) { $wKeys[$wi] = [string]$radialWheels[$wi].key }
  $radialForm.RenderWheel($names, $activeLocalIdx, $hoveredIdx, $aimDx, $aimDy, $meta, $px, $py, [string]$wObj.name, $radialWheelIdx, $wCount, $wKeys)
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
  Write-Host ("Switch preset : Z / X   (hold 1-6 or Alt for 7 radials, scroll to cycle)")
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

  # GTA-Style 7 Radial Preset Wheels: Keys 1-6 open radials 1-6, Alt opens radial 7 intact, cursor centered every open
  $trigDownNow = [VectorMapWin32]::IsDown([int]$p.vk)
  if (-not $radialOpen -and $radialReady -and -not $trigDownNow) {
    for ($wi = 0; $wi -lt $radialWheels.Count; $wi++) {
      $wVk = [int]$radialWheels[$wi].vk
      $wKeyDown = ($wVk -gt 0) -and ($p.vk -ne $wVk) -and [VectorMapWin32]::IsDown($wVk)
      $wPrev = if ($wi -lt $radialPrevWheelKeys.Length) { $radialPrevWheelKeys[$wi] } else { $false }
      if ($wKeyDown -and -not $wPrev) {
        $radialOpen = $true
        $radialWheelIdx = $wi
        $radialTriggerVk = $wVk
        $radialHovered = -1
        $radialLastDrawKey = ''
        $scrNow = [System.Windows.Forms.Screen]::FromPoint([System.Windows.Forms.Cursor]::Position).Bounds
        $cxScr = [int]($scrNow.Left + $scrNow.Width * 0.5)
        $cyScr = [int]($scrNow.Top + $scrNow.Height * 0.5)
        $radialBackdrop.Bounds = $scrNow
        $radialForm.Location = New-Object System.Drawing.Point([int]($cxScr - 310), [int]($cyScr - 310))
        $radialForm.ResetSmoothAim()
        [VectorMapWin32]::MakeClickThrough($radialBackdrop.Handle)
        [void][VectorMapWin32]::ShowWindow($radialBackdrop.Handle, 4)
        [void][VectorMapWin32]::ShowWindow($radialForm.Handle, 5)
        Update-RadialWheel -1 0 0
        [VectorMapWin32]::EnterRadialMode($radialForm.Handle, $cxScr, $cyScr)
        [System.Windows.Forms.Application]::DoEvents()
        break
      }
    }
  }
  if ($radialOpen) {
    # Pressing any other radial key (1-6 / Alt) while open switches directly to that wheel's presets
    for ($wi = 0; $wi -lt $radialWheels.Count; $wi++) {
      $wVk = [int]$radialWheels[$wi].vk
      $wKeyDown = ($wVk -gt 0) -and ($p.vk -ne $wVk) -and [VectorMapWin32]::IsDown($wVk)
      $wPrev = if ($wi -lt $radialPrevWheelKeys.Length) { $radialPrevWheelKeys[$wi] } else { $false }
      if ($wKeyDown -and -not $wPrev -and $wi -ne $radialWheelIdx) {
        $radialWheelIdx = $wi
        $radialLastDrawKey = ''
      }
    }
    $heldTrigger = [VectorMapWin32]::IsDown($radialTriggerVk)
    if ([VectorMapWin32]::IsDown(27)) {
      # Esc cancels without switching and returns cursor/focus to game
      $radialOpen = $false; $radialHovered = -1
      $radialForm.Hide(); $radialBackdrop.Hide()
      [VectorMapWin32]::ExitRadialMode()
      Show-HudPopup ("Kept: {0}" -f $presets[$activeIdx].name) "amber"
    } elseif ($heldTrigger) {
      [VectorMapWin32]::KeepRadialCursorFree()
      $wd = [VectorMapWin32]::ConsumeRadialWheelDelta()
      if ($wd -ne 0 -and $radialWheels.Count -gt 1) {
        $wc = $radialWheels.Count
        $radialWheelIdx = (($radialWheelIdx + $wd) % $wc + $wc) % $wc
        $radialLastDrawKey = ''
      }
      $wIndices = @($radialWheels[$radialWheelIdx].indices)
      $cxScr = $radialForm.Left + 310
      $cyScr = $radialForm.Top + 310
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
      $drawKey = ("{0}:{1}:{2}:{3}:{4}:{5}" -f $radialWheelIdx, $wIndices.Count, $activeIdx, $radialHovered, [int][Math]::Round($aimDx * 0.5), [int][Math]::Round($aimDy * 0.5))
      if ($drawKey -ne $radialLastDrawKey) {
        Update-RadialWheel $radialHovered $aimDx $aimDy
        $radialLastDrawKey = $drawKey
      }
      [System.Windows.Forms.Application]::DoEvents()
      for ($wi = 0; $wi -lt $radialWheels.Count -and $wi -lt $radialPrevWheelKeys.Length; $wi++) {
        $wVk = [int]$radialWheels[$wi].vk
        $radialPrevWheelKeys[$wi] = ($wVk -gt 0) -and ($p.vk -ne $wVk) -and [VectorMapWin32]::IsDown($wVk)
      }
      $radialPrevAlt = [VectorMapWin32]::IsDown(18)
      Start-Sleep -Milliseconds 4
      continue
    } else {
      # Trigger key released: confirm highlighted preset from active wheel, then return cursor/focus to game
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
  for ($wi = 0; $wi -lt $radialWheels.Count -and $wi -lt $radialPrevWheelKeys.Length; $wi++) {
    $wVk = [int]$radialWheels[$wi].vk
    $radialPrevWheelKeys[$wi] = ($wVk -gt 0) -and ($p.vk -ne $wVk) -and [VectorMapWin32]::IsDown($wVk)
  }
  $radialPrevAlt = [VectorMapWin32]::IsDown(18)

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
