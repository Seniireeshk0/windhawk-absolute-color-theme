param(
    [string]$HexColor = "#886CC4",
    [switch]$SelectionOnly
)

$ErrorActionPreference = 'SilentlyContinue'
$icoDir = "$env:LOCALAPPDATA\LunarIcons"
$uwpProd = "C:\ProgramData\LunarIcons\uwp_cache"
$logFile = "$icoDir\absolute_theme.log"
New-Item -ItemType Directory -Force -Path $icoDir | Out-Null

$HexColor = $HexColor.Trim()
if ($HexColor -notmatch '^#?[0-9A-Fa-f]{6}$') { $HexColor = "#886CC4" }
if (-not $HexColor.StartsWith("#")) { $HexColor = "#$HexColor" }

$csharp = @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public class UniversalThemeEngine {
    [DllImport("user32.dll", SetLastError = true)]
    static extern bool SetSysColors(int cElements, int[] lpaElements, int[] lpaRgbValues);
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, int uFlags, IntPtr dwItem1, IntPtr dwItem2);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern uint PrivateExtractIcons(string szFileName, int nIconIndex, int cxIcon, int cyIcon, IntPtr[] phicon, uint[] piconid, uint nIcons, uint flags);
    [DllImport("user32.dll")] static extern bool DestroyIcon(IntPtr hIcon);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr hObject);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr hWnd);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
    [StructLayout(LayoutKind.Sequential)] struct ICONINFO { public bool fIcon; public int xHotspot, yHotspot; public IntPtr hbmMask, hbmColor; }
    [DllImport("user32.dll")] static extern bool GetIconInfo(IntPtr hIcon, out ICONINFO piconinfo);
    [StructLayout(LayoutKind.Sequential)] struct BITMAP { public int bmType, bmWidth, bmHeight, bmWidthBytes; public ushort bmPlanes, bmBitsPixel; public IntPtr bmBits; }
    [DllImport("gdi32.dll")] static extern int GetObject(IntPtr hgdiobj, int cbBuffer, out BITMAP lpvObject);
    [StructLayout(LayoutKind.Sequential)] struct BITMAPINFOHEADER { public uint biSize; public int biWidth, biHeight; public ushort biPlanes, biBitCount; public uint biCompression, biSizeImage; public int biXPelsPerMeter, biYPelsPerMeter; public uint biClrUsed, biClrImportant; }
    [DllImport("gdi32.dll")] static extern int GetDIBits(IntPtr hdc, IntPtr hbmp, uint uStartScan, uint cScanLines, byte[] lpvBits, ref BITMAPINFOHEADER lpbi, uint uUsage);

    public static byte[,] Palette = new byte[4, 3];
    public static Color C0, C1, C2, C3, HiFill, HiBorder, HiMenu;

    static void RgbToHsl(int r, int g, int b, out double h, out double s, out double l) {
        double rd = r / 255.0, gd = g / 255.0, bd = b / 255.0;
        double max = Math.Max(rd, Math.Max(gd, bd));
        double min = Math.Min(rd, Math.Min(gd, bd));
        l = (max + min) / 2.0;
        if (max == min) { h = s = 0; }
        else {
            double d = max - min;
            s = l > 0.5 ? d / (2.0 - max - min) : d / (max + min);
            if (max == rd) h = (gd - bd) / d + (gd < bd ? 6 : 0);
            else if (max == gd) h = (bd - rd) / d + 2;
            else h = (rd - gd) / d + 4;
            h /= 6.0;
        }
    }

    static double Hue2Rgb(double p, double q, double t) {
        if (t < 0) t += 1; if (t > 1) t -= 1;
        if (t < 1.0 / 6.0) return p + (q - p) * 6.0 * t;
        if (t < 1.0 / 2.0) return q;
        if (t < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
        return p;
    }

    public static Color HslToRgb(double h, double s, double l) {
        double r, g, b;
        if (s == 0) { r = g = b = l; }
        else {
            double q = l < 0.5 ? l * (1 + s) : l + s - l * s;
            double p = 2 * l - q;
            r = Hue2Rgb(p, q, h + 1.0 / 3.0);
            g = Hue2Rgb(p, q, h);
            b = Hue2Rgb(p, q, h - 1.0 / 3.0);
        }
        return Color.FromArgb(255, (int)Math.Round(r * 255), (int)Math.Round(g * 255), (int)Math.Round(b * 255));
    }

    public static void InitPalette(string hex) {
        hex = hex.TrimStart('#');
        int r = Convert.ToInt32(hex.Substring(0, 2), 16);
        int g = Convert.ToInt32(hex.Substring(2, 2), 16);
        int b = Convert.ToInt32(hex.Substring(4, 2), 16);
        double h, s, l;
        RgbToHsl(r, g, b, out h, out s, out l);

        C0 = HslToRgb(h, Math.Min(s, 0.52), 0.11);
        C1 = HslToRgb(h, Math.Min(s, 0.48), 0.39);
        C2 = HslToRgb(h, Math.Min(s, 0.54), 0.77);
        C3 = HslToRgb(h, Math.Min(s, 0.30), 0.97);

        Palette[0, 0] = C0.R; Palette[0, 1] = C0.G; Palette[0, 2] = C0.B;
        Palette[1, 0] = C1.R; Palette[1, 1] = C1.G; Palette[1, 2] = C1.B;
        Palette[2, 0] = C2.R; Palette[2, 1] = C2.G; Palette[2, 2] = C2.B;
        Palette[3, 0] = C3.R; Palette[3, 1] = C3.G; Palette[3, 2] = C3.B;

        HiFill   = HslToRgb(h, Math.Min(s, 0.55), 0.58);
        HiBorder = HslToRgb(h, Math.Min(s, 0.62), 0.73);
        HiMenu   = HslToRgb(h, Math.Min(s, 0.50), 0.52);
    }

    public static byte[] BuildAccentPaletteBytes(string hex) {
        hex = hex.TrimStart('#');
        int r = Convert.ToInt32(hex.Substring(0, 2), 16);
        int g = Convert.ToInt32(hex.Substring(2, 2), 16);
        int b = Convert.ToInt32(hex.Substring(4, 2), 16);
        double h, s, l;
        RgbToHsl(r, g, b, out h, out s, out l);
        double[] lums = { 0.95, 0.86, 0.75, 0.58, 0.48, 0.37, 0.25, 0.16 };
        byte[] bytes = new byte[32];
        for (int i = 0; i < 8; i++) {
            var c = HslToRgb(h, Math.Min(s, 0.58), lums[i]);
            bytes[i * 4 + 0] = c.R;
            bytes[i * 4 + 1] = c.G;
            bytes[i * 4 + 2] = c.B;
            bytes[i * 4 + 3] = 0;
        }
        return bytes;
    }

    public static bool ApplyLiveSysColors() {
        int[] els = { 13, 26, 29 };
        int[] cols = {
            HiFill.R   | (HiFill.G   << 8) | (HiFill.B   << 16),
            HiBorder.R | (HiBorder.G << 8) | (HiBorder.B << 16),
            HiMenu.R   | (HiMenu.G   << 8) | (HiMenu.B   << 16)
        };
        bool ok = SetSysColors(els.Length, els, cols);
        UIntPtr res;
        SendMessageTimeout((IntPtr)0xFFFF, 0x0015, UIntPtr.Zero, null, 2, 1500, out res);
        SendMessageTimeout((IntPtr)0xFFFF, 0x001A, UIntPtr.Zero, "ImmersiveColorSet", 2, 1500, out res);
        return ok;
    }

    static void LerpPalette(double t, out byte r, out byte g, out byte b) {
        double[] pos = { 0.00, 0.32, 0.70, 1.00 };
        t = Math.Max(0.0, Math.Min(1.0, t));
        int idx = 0;
        for (int i = 0; i < pos.Length - 1; i++) if (t >= pos[i] && t <= pos[i + 1]) { idx = i; break; }
        double u = (t - pos[idx]) / (pos[idx + 1] - pos[idx]);
        r = (byte)Math.Round(Palette[idx, 0] + (Palette[idx + 1, 0] - Palette[idx, 0]) * u);
        g = (byte)Math.Round(Palette[idx, 1] + (Palette[idx + 1, 1] - Palette[idx, 1]) * u);
        b = (byte)Math.Round(Palette[idx, 2] + (Palette[idx + 1, 2] - Palette[idx, 2]) * u);
    }

    public static Bitmap RecolorBitmap(Bitmap src) {
        int w = src.Width, h = src.Height;
        using (var argb = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(argb)) { g.Clear(Color.Transparent); g.DrawImage(src, 0, 0, w, h); }
            var dst = new Bitmap(w, h, PixelFormat.Format32bppArgb);
            var sData = argb.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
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
            argb.UnlockBits(sData); dst.UnlockBits(dData);
            return dst;
        }
    }

    public static void RecolorIcoInPlace(string icoPath) {
        try {
            using (var ic = new Icon(icoPath, 256, 256))
            using (var src = ic.ToBitmap())
            using (var dst = RecolorBitmap(src)) {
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
        } catch {}
    }

    public static void RecolorPngInPlace(string pngPath) {
        try {
            byte[] raw = File.ReadAllBytes(pngPath);
            using (var ms = new MemoryStream(raw))
            using (var src = new Bitmap(ms))
            using (var dst = RecolorBitmap(src)) {
                dst.Save(pngPath, ImageFormat.Png);
            }
        } catch {}
    }

    static GraphicsPath RRect(RectangleF r, float rad) {
        var p = new GraphicsPath(); float d = rad * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }

    public static void GenerateTaskbarButtons(string outDir) {
        // Start button (256x256)
        using (var bmp = new Bitmap(256, 256, PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(bmp)) {
            g.Clear(Color.Transparent); g.SmoothingMode = SmoothingMode.HighQuality;
            RectangleF full = new RectangleF(56, 56, 144, 144);
            using (var br = new LinearGradientBrush(full, C3, C1, 45f)) {
                var cb = new ColorBlend();
                cb.Colors = new[] { C3, C2, HiFill, C1 };
                cb.Positions = new[] { 0f, 0.35f, 0.72f, 1f };
                br.InterpolationColors = cb;
                float gap = 12f, sz = 66f, rad = 8f;
                foreach (var r in new[] { new RectangleF(56,56,sz,sz), new RectangleF(56+sz+gap,56,sz,sz), new RectangleF(56,56+sz+gap,sz,sz), new RectangleF(56+sz+gap,56+sz+gap,sz,sz) }) {
                    using (var p = RRect(r, rad)) g.FillPath(br, p);
                }
            }
            bmp.Save(Path.Combine(outDir, "start_btn.png"), ImageFormat.Png);
        }
        // Task View button (256x256)
        using (var bmp = new Bitmap(256, 256, PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(bmp)) {
            g.Clear(Color.Transparent); g.SmoothingMode = SmoothingMode.HighQuality;
            RectangleF backR = new RectangleF(54, 96, 104, 104);
            using (var bp = RRect(backR, 14f)) using (var bBr = new LinearGradientBrush(backR, HiFill, C1, 45f)) g.FillPath(bBr, bp);
            RectangleF frontR = new RectangleF(98, 56, 104, 104);
            using (var fp = RRect(frontR, 14f)) using (var fBr = new LinearGradientBrush(frontR, C3, C2, 45f)) g.FillPath(fBr, fp);
            bmp.Save(Path.Combine(outDir, "taskview_btn.png"), ImageFormat.Png);
        }
        // Search icon button (supersampled 512 -> 64)
        using (var hi = new Bitmap(512, 512, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(hi)) {
                g.Clear(Color.Transparent); g.SmoothingMode = SmoothingMode.HighQuality; g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                RectangleF bounds = new RectangleF(112, 112, 288, 288);
                using (var br = new LinearGradientBrush(bounds, C3, C1, 45f)) {
                    var cb = new ColorBlend();
                    cb.Colors = new[] { C3, C2, HiFill, C1 };
                    cb.Positions = new[] { 0f, 0.35f, 0.72f, 1f };
                    br.InterpolationColors = cb;
                    using (var pen = new Pen(br, 34f) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
                        g.DrawEllipse(pen, 130, 130, 186, 186);
                        g.DrawLine(pen, 294, 294, 380, 380);
                    }
                }
            }
            using (var lo = new Bitmap(64, 64, PixelFormat.Format32bppArgb))
            using (var g2 = Graphics.FromImage(lo)) {
                g2.Clear(Color.Transparent); g2.SmoothingMode = SmoothingMode.HighQuality; g2.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g2.DrawImage(hi, 0, 0, 64, 64);
                lo.Save(Path.Combine(outDir, "search_icon_square.png"), ImageFormat.Png);
            }
        }
    }
}
"@
Add-Type -TypeDefinition $csharp -ReferencedAssemblies System.Drawing
[UniversalThemeEngine]::InitPalette($HexColor)

# 1. Always apply Selection + Accent Color
Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "AutoColorization" -Value 0 -Type DWord
$ck = "HKCU:\Control Panel\Colors"
$f = [UniversalThemeEngine]::HiFill
$b = [UniversalThemeEngine]::HiBorder
$m = [UniversalThemeEngine]::HiMenu
Set-ItemProperty -Path $ck -Name "Hilight"          -Value "$($f.R) $($f.G) $($f.B)"
Set-ItemProperty -Path $ck -Name "HotTrackingColor" -Value "$($b.R) $($b.G) $($b.B)"
Set-ItemProperty -Path $ck -Name "MenuHilight"      -Value "$($m.R) $($m.G) $($m.B)"

$dwmKey = "HKCU:\Software\Microsoft\Windows\DWM"
$accKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent"
$abgr = [BitConverter]::ToInt32([byte[]]@($f.R, $f.G, $f.B, 0xFF), 0)
$argb = [BitConverter]::ToInt32([byte[]]@($f.B, $f.G, $f.R, 0xC4), 0)
Set-ItemProperty -Path $dwmKey -Name "AccentColor"           -Value $abgr -Type DWord
Set-ItemProperty -Path $dwmKey -Name "ColorizationColor"     -Value $argb -Type DWord
Set-ItemProperty -Path $dwmKey -Name "ColorizationAfterglow" -Value $argb -Type DWord
Set-ItemProperty -Path $accKey -Name "AccentColorMenu"       -Value $abgr -Type DWord
Set-ItemProperty -Path $accKey -Name "AccentPalette"         -Value ([UniversalThemeEngine]::BuildAccentPaletteBytes($HexColor)) -Type Binary
[UniversalThemeEngine]::ApplyLiveSysColors() | Out-Null

if ($SelectionOnly) {
    "Applied SelectionOnly for $HexColor at $(Get-Date)" | Out-File $logFile -Append -Encoding utf8
    exit 0
}

# 2. Re-tint all .ico files in LunarIcons + regenerate Taskbar Start/Search/TaskView PNGs
Get-ChildItem $icoDir -Filter "*.ico" | ForEach-Object {
    [UniversalThemeEngine]::RecolorIcoInPlace($_.FullName)
}
[UniversalThemeEngine]::GenerateTaskbarButtons($icoDir)

# 3. Re-tint UWP PNG cache if writable
if (Test-Path $uwpProd) {
    Get-ChildItem $uwpProd -Filter "*.png" | ForEach-Object {
        [UniversalThemeEngine]::RecolorPngInPlace($_.FullName)
    }
}

# 4. Refresh Shell + StartMenu
[UniversalThemeEngine]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
Stop-Process -Name StartMenuExperienceHost -Force -ErrorAction SilentlyContinue
"Full theme applied for $HexColor at $(Get-Date)" | Out-File $logFile -Append -Encoding utf8
