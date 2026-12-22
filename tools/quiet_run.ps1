# Runs Godot with a real window (pictures, frame times) on a desktop of its own, so it never shows on the
# user's screen and can't take their keyboard, mouse or focus: they may be playing something else.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/quiet_run.ps1 <out.txt> <seconds> <Godot's arguments...>
$out = $args[0]
$seconds = [int]$args[1]
$rest = @($args[2..($args.Count - 1)])
if ($rest -notcontains '--') { $rest += '--' }
$rest += '--no-mouse'   # (Screens.take_mouse: a hidden window would still lock the user's mouse to its box)
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class Quiet {
  [StructLayout(LayoutKind.Sequential)] struct SA { public int n; public IntPtr d; public int inherit; }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct SI { public int cb; public string r; public string desktop; public string title;
    public int x, y, w, h, cx, cy, fill, flags; public short show, r2; public IntPtr r3, hin, hout, herr; }
  [StructLayout(LayoutKind.Sequential)] struct PI { public IntPtr p, t; public int pid, tid; }
  [StructLayout(LayoutKind.Sequential)] struct JB { public long a, b; public uint flags; public UIntPtr c, d; public uint e; public UIntPtr f; public uint g, h; }
  [StructLayout(LayoutKind.Sequential)] struct IO { public ulong a, b, c, d, e, f; }
  [StructLayout(LayoutKind.Sequential)] struct JE { public JB basic; public IO io; public UIntPtr a, b, c, d; }
  [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateDesktop(string n, IntPtr a, IntPtr b, int f, uint access, IntPtr sa);
  [DllImport("user32.dll")] static extern bool CloseDesktop(IntPtr h);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateFile(string n, uint a, uint s, ref SA sa, uint c, uint f, IntPtr t);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcess(string app, string cmd, IntPtr a, IntPtr b, bool inh, uint fl, IntPtr env, string dir, ref SI si, out PI pi);
  [DllImport("kernel32.dll")] static extern IntPtr CreateJobObject(IntPtr a, string n);
  [DllImport("kernel32.dll")] static extern bool SetInformationJobObject(IntPtr j, int c, ref JE i, int n);
  [DllImport("kernel32.dll")] static extern bool AssignProcessToJobObject(IntPtr j, IntPtr p);
  [DllImport("kernel32.dll")] static extern uint ResumeThread(IntPtr t);
  [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
  [DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr h, out int code);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  public static int Run(string cmd, string dir, string file, int seconds) {
    IntPtr desk = CreateDesktop("quiet_tests", IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
    if (desk == IntPtr.Zero) { Console.Error.WriteLine("no desktop: " + Marshal.GetLastWin32Error()); return 98; }   // (never on the user's own instead)
    SA sa = new SA(); sa.n = Marshal.SizeOf(sa); sa.inherit = 1;
    IntPtr f = CreateFile(file, 0x40000000, 3, ref sa, 2, 0x80, IntPtr.Zero);
    IntPtr nul = CreateFile("NUL", 0x80000000, 3, ref sa, 3, 0, IntPtr.Zero);
    SI si = new SI(); si.cb = Marshal.SizeOf(si); si.desktop = "WinSta0\\quiet_tests"; si.flags = 0x100; si.hin = nul; si.hout = f; si.herr = f;
    IntPtr job = CreateJobObject(IntPtr.Zero, null);   // (everything it starts goes when this does)
    JE je = new JE(); je.basic.flags = 0x2000; SetInformationJobObject(job, 9, ref je, Marshal.SizeOf(je));
    PI pi;
    if (!CreateProcess(null, cmd, IntPtr.Zero, IntPtr.Zero, true, 0x08004004, IntPtr.Zero, dir, ref si, out pi)) { Console.Error.WriteLine("didn't start: " + Marshal.GetLastWin32Error()); return 97; }
    // (0x4000: less urgent than what the user is playing)
    AssignProcessToJobObject(job, pi.p); ResumeThread(pi.t);
    int code = 124;
    if (WaitForSingleObject(pi.p, (uint)seconds * 1000) == 0) GetExitCodeProcess(pi.p, out code);
    CloseHandle(job); CloseHandle(f); CloseHandle(nul); CloseHandle(pi.t); CloseHandle(pi.p); CloseDesktop(desk);
    return code;
  }
}
"@
# (which Godot: the GODOT variable, the owner's own copy, "godot" from your PATH, as in tools/godot_path.sh)
$godot = "C:\Users\Razonard\Downloads\Godot_v4.8-stable_win64_console.exe"
if ($env:GODOT) { $godot = $env:GODOT }
elseif (-not (Test-Path $godot)) { $godot = (Get-Command godot -ErrorAction Stop).Source }
$line = '"' + $godot + '" ' + (($rest | ForEach-Object { if ($_ -match '[\s;]') { '"' + $_ + '"' } else { $_ } }) -join ' ')
exit [Quiet]::Run($line, (Get-Location).Path, $out, $seconds)
