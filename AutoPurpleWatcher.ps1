# Auto-Purple Watcher: automatically converts any new .lnk shortcut icon to Lunar Amethyst purple
$ErrorActionPreference = 'SilentlyContinue'
$icoDir = "$env:LOCALAPPDATA\LunarIcons"
$logFile = "$icoDir\auto_purple.log"
New-Item -ItemType Directory -Force -Path $icoDir | Out-Null

$csharp = @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public class AutoPurpleCore {
    [StructLayout(LayoutKind.Sequential)] struct SIZE { public int cx, cy; public SIZE(int x, int y) { cx = x; cy = y; } }
    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b")]
    interface IShellItemImageFactory { [PreserveSig] int GetImage(SIZE size, int flags, out IntPtr phbm); }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern int SHCreateItemFromParsingName(string pszPath, IntPtr pbc, ref Guid riid, out IShellItemImageFactory ppv);
    [DllImport("shell32.dll")] public static extern void SHChangeNotify(int wEventId, int uFlags, IntPtr dwItem1, IntPtr dwItem2);
    [DllImport("user32.dll")] public static extern int GetSysColor(int nIndex);
    [DllImport("user32.dll", SetLastError = true)] public static extern bool SetSysColors(int cElements, int[] lpaElements, int[] lpaRgbValues);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr hObject);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr hWnd);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
    [StructLayout(LayoutKind.Sequential)] struct BITMAP { public int bmType, bmWidth, bmHeight, bmWidthBytes; public ushort bmPlanes, bmBitsPixel; public IntPtr bmBits; }
    [DllImport("gdi32.dll")] static extern int GetObject(IntPtr hgdiobj, int cbBuffer, out BITMAP lpvObject);
    [StructLayout(LayoutKind.Sequential)] struct BITMAPINFOHEADER { public uint biSize; public int biWidth, biHeight; public ushort biPlanes, biBitCount; public uint biCompression, biSizeImage; public int biXPelsPerMeter, biYPelsPerMeter; public uint biClrUsed, biClrImportant; }
    [DllImport("gdi32.dll")] static extern int GetDIBits(IntPtr hdc, IntPtr hbmp, uint uStartScan, uint cScanLines, byte[] lpvBits, ref BITMAPINFOHEADER lpbi, uint uUsage);

    static Bitmap HBitmapToArgb32(IntPtr hBitmap) {
        BITMAP bm; GetObject(hBitmap, Marshal.SizeOf(typeof(BITMAP)), out bm);
        int w = bm.bmWidth, h = bm.bmHeight;
        var bi = new BITMAPINFOHEADER { biSize = (uint)Marshal.SizeOf(typeof(BITMAPINFOHEADER)), biWidth = w, biHeight = -h, biPlanes = 1, biBitCount = 32 };
        byte[] bits = new byte[w * h * 4];
        IntPtr hdc = GetDC(IntPtr.Zero);
        GetDIBits(hdc, hBitmap, 0, (uint)h, bits, ref bi, 0);
        ReleaseDC(IntPtr.Zero, hdc);
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        var data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bits, 0, data.Scan0, bits.Length);
        bmp.UnlockBits(data);
        return bmp;
    }

    static void LerpPalette(double t, out byte r, out byte g, out byte b) {
        double[] pos = { 0.00, 0.32, 0.70, 1.00 };
        byte[,] col = { { 24, 15, 44 }, { 88, 64, 138 }, { 188, 168, 228 }, { 248, 245, 255 } };
        t = Math.Max(0.0, Math.Min(1.0, t));
        int idx = 0;
        for (int i = 0; i < pos.Length - 1; i++) if (t >= pos[i] && t <= pos[i + 1]) { idx = i; break; }
        double u = (t - pos[idx]) / (pos[idx + 1] - pos[idx]);
        r = (byte)Math.Round(col[idx, 0] + (col[idx + 1, 0] - col[idx, 0]) * u);
        g = (byte)Math.Round(col[idx, 1] + (col[idx + 1, 1] - col[idx, 1]) * u);
        b = (byte)Math.Round(col[idx, 2] + (col[idx + 1, 2] - col[idx, 2]) * u);
    }

    public static bool ConvertShortcutIcon(string lnkPath, string icoPath) {
        Guid iid = typeof(IShellItemImageFactory).GUID;
        IShellItemImageFactory factory;
        if (SHCreateItemFromParsingName(lnkPath, IntPtr.Zero, ref iid, out factory) != 0 || factory == null) return false;
        IntPtr hbm;
        int hr = factory.GetImage(new SIZE(256, 256), 0x05, out hbm);
        if (hr != 0 || hbm == IntPtr.Zero) hr = factory.GetImage(new SIZE(256, 256), 0x00, out hbm);
        if (hr != 0 || hbm == IntPtr.Zero) return false;
        try {
            using (var src = HBitmapToArgb32(hbm)) {
                int w = src.Width, h = src.Height;
                using (var dst = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
                    var sData = src.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                    var dData = dst.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    byte[] sb = new byte[w * h * 4], db = new byte[w * h * 4];
                    Marshal.Copy(sData.Scan0, sb, 0, sb.Length);
                    double minL = 1.0, maxL = 0.0;
                    for (int i = 0; i < sb.Length; i += 4) {
                        if (sb[i + 3] < 20) continue;
                        double l = (0.299 * sb[i + 2] + 0.587 * sb[i + 1] + 0.114 * sb[i]) / 255.0;
                        if (l < minL) minL = l; if (l > maxL) maxL = l;
                    }
                    if (maxL - minL < 0.08) { minL = 0.0; maxL = 1.0; }
                    for (int i = 0; i < sb.Length; i += 4) {
                        byte a = sb[i + 3];
                        if (a == 0) continue;
                        double l = (0.299 * sb[i + 2] + 0.587 * sb[i + 1] + 0.114 * sb[i]) / 255.0;
                        double norm = (l - minL) / (maxL - minL);
                        double bl = Math.Pow(Math.Max(0, Math.Min(1, 0.45 * l + 0.55 * norm)), 0.85) * 0.90 + 0.10;
                        byte nr, ng, nb; LerpPalette(bl, out nr, out ng, out nb);
                        db[i] = nb; db[i + 1] = ng; db[i + 2] = nr; db[i + 3] = a;
                    }
                    Marshal.Copy(db, 0, dData.Scan0, db.Length);
                    src.UnlockBits(sData); dst.UnlockBits(dData);

                    int[] sizes = { 256, 128, 64, 48, 32, 16 };
                    var pngs = new List<byte[]>();
                    foreach (int s in sizes) {
                        using (var bmp = new Bitmap(s, s, PixelFormat.Format32bppArgb))
                        using (var g = Graphics.FromImage(bmp)) {
                            g.Clear(Color.Transparent); g.SmoothingMode = SmoothingMode.HighQuality; g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                            g.DrawImage(dst, 0, 0, s, s);
                            using (var ms = new MemoryStream()) { bmp.Save(ms, ImageFormat.Png); pngs.Add(ms.ToArray()); }
                        }
                    }
                    using (var fs = new FileStream(icoPath, FileMode.Create, FileAccess.Write))
                    using (var bw = new BinaryWriter(fs)) {
                        bw.Write((ushort)0); bw.Write((ushort)1); bw.Write((ushort)sizes.Length);
                        int off = 6 + sizes.Length * 16;
                        for (int i = 0; i < sizes.Length; i++) {
                            int s = sizes[i];
                            bw.Write((byte)(s >= 256 ? 0 : s)); bw.Write((byte)(s >= 256 ? 0 : s));
                            bw.Write((byte)0); bw.Write((byte)0); bw.Write((ushort)1); bw.Write((ushort)32);
                            bw.Write((uint)pngs[i].Length); bw.Write((uint)off); off += pngs[i].Length;
                        }
                        foreach (var b in pngs) bw.Write(b);
                    }
                }
            }
            return true;
        } finally { DeleteObject(hbm); }
    }
}
"@
Add-Type -TypeDefinition $csharp -ReferencedAssemblies System.Drawing

$wsh = New-Object -ComObject WScript.Shell
$pending = New-Object System.Collections.Concurrent.ConcurrentQueue[string]

$watchDirs = @(
    ([Environment]::GetFolderPath('Desktop')),
    "$env:APPDATA\Microsoft\Windows\Start Menu\Programs"
)
$watchers = @()
foreach ($d in $watchDirs) {
    if (Test-Path $d) {
        $fsw = New-Object System.IO.FileSystemWatcher
        $fsw.Path = $d
        $fsw.Filter = "*.lnk"
        $fsw.IncludeSubdirectories = ($d -like "*Start Menu*")
        $fsw.EnableRaisingEvents = $true
        Register-ObjectEvent -InputObject $fsw -EventName Created -Action {
            $pending.Enqueue($Event.SourceEventArgs.FullPath)
        } | Out-Null
        $watchers += $fsw
    }
}

"AutoPurpleWatcher started at $(Get-Date)" | Out-File $logFile -Append -Encoding utf8

# Re-apply selection color from registry (or default #886CC4) whenever live GetSysColor drifts (e.g. after sleep/unlock!)
function Ensure-LiveSelectionColor {
    try {
        $ck = Get-ItemProperty "HKCU:\Control Panel\Colors" -ErrorAction SilentlyContinue
        $hiParts  = (($ck.Hilight          -replace '[^\d ]','') -split '\s+') | Where-Object { $_ -ne '' }
        $hotParts = (($ck.HotTrackingColor -replace '[^\d ]','') -split '\s+') | Where-Object { $_ -ne '' }
        $mnParts  = (($ck.MenuHilight      -replace '[^\d ]','') -split '\s+') | Where-Object { $_ -ne '' }
        if ($hiParts.Count -lt 3)  { $hiParts  = @(136, 108, 196) }
        if ($hotParts.Count -lt 3) { $hotParts = @(172, 146, 226) }
        if ($mnParts.Count -lt 3)  { $mnParts  = @(120,  92, 182) }
        $wantHi  = ([int]$hiParts[0])  -bor (([int]$hiParts[1])  -shl 8) -bor (([int]$hiParts[2])  -shl 16)
        $wantHot = ([int]$hotParts[0]) -bor (([int]$hotParts[1]) -shl 8) -bor (([int]$hotParts[2]) -shl 16)
        $wantMn  = ([int]$mnParts[0])  -bor (([int]$mnParts[1])  -shl 8) -bor (([int]$mnParts[2])  -shl 16)
        # Never lock onto default Windows blue (#0078D7)
        if ($wantHi -eq 0x00D77800) {
            $wantHi = (136 -bor (108 -shl 8) -bor (196 -shl 16))
            $wantHot = (172 -bor (146 -shl 8) -bor (226 -shl 16))
            $wantMn = (120 -bor (92 -shl 8) -bor (182 -shl 16))
            Set-ItemProperty "HKCU:\Control Panel\Colors" -Name "Hilight" -Value "136 108 196"
            Set-ItemProperty "HKCU:\Control Panel\Colors" -Name "HotTrackingColor" -Value "172 146 226"
            Set-ItemProperty "HKCU:\Control Panel\Colors" -Name "MenuHilight" -Value "120 92 182"
        }
        $liveHi  = [AutoPurpleCore]::GetSysColor(13)
        $liveHot = [AutoPurpleCore]::GetSysColor(26)
        if ($liveHi -ne $wantHi -or $liveHot -ne $wantHot) {
            [AutoPurpleCore]::SetSysColors(3, [int[]]@(13, 26, 29), [int[]]@($wantHi, $wantHot, $wantMn)) | Out-Null
            "Restored live SysColors after sleep/reset at $(Get-Date)" | Out-File $logFile -Append -Encoding utf8
        }
    } catch {}
}

Ensure-LiveSelectionColor

# 100% event-driven (ZERO polling timer wakeups = zero battery impact!):
# Reacts automatically on wake from sleep, screen unlock, or Windows theme/color reset
Register-ObjectEvent -InputObject ([Microsoft.Win32.SystemEvents]) -EventName SessionSwitch -Action {
    Start-Sleep -Milliseconds 800
    Ensure-LiveSelectionColor
} | Out-Null
Register-ObjectEvent -InputObject ([Microsoft.Win32.SystemEvents]) -EventName PowerModeChanged -Action {
    Start-Sleep -Milliseconds 1200
    Ensure-LiveSelectionColor
} | Out-Null
Register-ObjectEvent -InputObject ([Microsoft.Win32.SystemEvents]) -EventName UserPreferenceChanged -Action {
    Ensure-LiveSelectionColor
} | Out-Null

while ($true) {
    Wait-Event -Timeout 3600 | Out-Null
    $path = $null
    while ($pending.TryDequeue([ref]$path)) {
        Start-Sleep -Milliseconds 1500
        if (-not (Test-Path $path)) { continue }
        try {
            $sc = $wsh.CreateShortcut($path)
            if ($sc.IconLocation -like "*LunarIcons*") { continue }
            $safe = ([IO.Path]::GetFileNameWithoutExtension($path) -replace '[^a-zA-Z0-9]', '_').ToLower()
            $hash = [Math]::Abs($path.ToLower().GetHashCode()).ToString("x8")
            $icoPath = Join-Path $icoDir "auto_${safe}_${hash}.ico"
            if ([AutoPurpleCore]::ConvertShortcutIcon($path, $icoPath)) {
                $sc.IconLocation = "$icoPath,0"
                $sc.Save()
                [AutoPurpleCore]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
                "Auto-purpled: $path -> $icoPath at $(Get-Date)" | Out-File $logFile -Append -Encoding utf8
            }
        } catch {}
    }
}
