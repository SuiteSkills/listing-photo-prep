<#
  Prep-ListingPhotos.ps1  (Listing Photo Prep)
  Gets phone photos ready for Mercari / eBay / Poshmark listings in one step:
    - turns sideways photos upright (EXIF rotation), and fixes upside-down overhead shots
      by reading the text on the item (Windows' built-in OCR)
    - crops to a square (center crop, or "find the item" on plain backgrounds)
    - gently brightens dark photos and adds a little contrast
    - resizes (1080 / 1600 / 2048) and saves a high-quality JPG
    - removes GPS location and all other hidden metadata (camera, date, serial numbers)
  Results go into a "Ready to List" folder next to the photos. The original photos are
  only ever read, never changed, moved or deleted. Nothing is uploaded anywhere.

  Usage:
    .\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie"            # a folder (or several)
    .\Prep-ListingPhotos.ps1 photo1.jpg photo2.heic             # individual photos
    .\Prep-ListingPhotos.ps1 <folder> -Size 2048 -Border        # options, see below
    .\Prep-ListingPhotos.ps1 -Setup                             # choose and save default settings
  Or drag a folder onto "Prep Listing Photos.bat". See README.md.
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)][string[]]$Path,
    [switch]$NoBrighten,                         # don't brighten / add contrast
    [switch]$NoAutoUpright,                      # don't turn photos upright by reading the text on the item
    [ValidateSet(1080, 1600, 2048)][int]$Size,    # output size in pixels (default 1600)
    [switch]$KeepAspect,                         # keep the photo's shape instead of cropping square
    [switch]$AutoCrop,                           # find the item on a plain background and crop around it
    [switch]$Border,                             # add a small white border
    [string]$Prefix,                             # file name prefix; default: folder name (or "item")
    [ValidateRange(70, 100)][int]$Quality = 92,  # JPG quality
    [switch]$Setup,                              # ask for settings and save them as the defaults
    [switch]$ShowSettings,                       # print the saved settings and exit
    [switch]$IgnoreSavedSettings                 # use built-in defaults (for testing)
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Runtime.WindowsRuntime

$PhotoExt = @('.jpg', '.jpeg', '.jfif', '.png', '.heic', '.heif', '.webp', '.bmp', '.tif', '.tiff')
$OutName = 'Ready to List'

# ---------------------------------------------------------------- settings ----------
$SettingsFile = Join-Path $env:APPDATA 'Listing Photo Prep\settings.json'
$Defaults = [ordered]@{ Brighten = $true; AutoUpright = $true; Size = 1600; Shape = 'square'; Border = $false; Prefix = '' }

function Get-Settings {
    $s = [ordered]@{}
    foreach ($k in $Defaults.Keys) { $s[$k] = $Defaults[$k] }
    if (-not $IgnoreSavedSettings -and (Test-Path -LiteralPath $SettingsFile)) {
        try {
            $j = Get-Content -LiteralPath $SettingsFile -Raw | ConvertFrom-Json
            if ($null -ne $j.Brighten) { $s.Brighten = [bool]$j.Brighten }
            if ($null -ne $j.AutoUpright) { $s.AutoUpright = [bool]$j.AutoUpright }
            if (@(1080, 1600, 2048) -contains [int]$j.Size) { $s.Size = [int]$j.Size }
            if (@('square', 'item', 'original') -contains [string]$j.Shape) { $s.Shape = [string]$j.Shape }
            if ($null -ne $j.Border) { $s.Border = [bool]$j.Border }
            if ($null -ne $j.Prefix) { $s.Prefix = [string]$j.Prefix }
        } catch { Write-Host "  (Couldn't read saved settings, using the standard ones.)" }
    }
    $s
}

function Format-Settings($s) {
    $shape = switch ($s.Shape) { 'item' { 'square, centered on the item' } 'original' { 'original shape' } default { 'square, center crop' } }
    $names = if ($s.Prefix) { "$($s.Prefix)_01.jpg ..." } else { 'folder name (or item_01.jpg ...)' }
    "Settings: {0} px, {1}, brighten {2}, auto-upright {5}, border {3}, names: {4}" -f $s.Size, $shape,
        $(if ($s.Brighten) { 'ON' } else { 'OFF' }), $(if ($s.Border) { 'ON' } else { 'OFF' }), $names,
        $(if ($s.AutoUpright) { 'ON' } else { 'OFF' })
}

function Read-Choice([string]$question, [string[]]$options, [int]$current) {
    Write-Host ""
    Write-Host $question
    for ($i = 0; $i -lt $options.Count; $i++) {
        $mark = if ($i -eq $current) { '  <- current' } else { '' }
        Write-Host ("   {0}) {1}{2}" -f ($i + 1), $options[$i], $mark)
    }
    while ($true) {
        $a = Read-Host "Type a number and press Enter (just Enter keeps the current choice)"
        if ([string]::IsNullOrWhiteSpace($a)) { return $current }
        $n = 0
        if ([int]::TryParse($a.Trim(), [ref]$n) -and $n -ge 1 -and $n -le $options.Count) { return $n - 1 }
        Write-Host "   Please type a number from 1 to $($options.Count)."
    }
}

if ($ShowSettings) { Write-Host (Format-Settings (Get-Settings)); exit 0 }

if ($Setup) {
    $s = Get-Settings
    Write-Host ""
    Write-Host "=== Listing Photo Prep settings ==="
    $s.Brighten = (Read-Choice "Brighten dark photos (gently, colors stay accurate)?" @('Yes', 'No') $(if ($s.Brighten) { 0 } else { 1 })) -eq 0
    $sizes = @(1080, 1600, 2048)
    $s.Size = $sizes[(Read-Choice "Photo size?" @('1080 px (smaller files)', '1600 px (recommended)', '2048 px (most detail)') ([array]::IndexOf($sizes, [int]$s.Size)))]
    $shapes = @('square', 'item', 'original')
    $s.Shape = $shapes[(Read-Choice "Photo shape?" @('Square, center crop (works for every photo)',
        'Square, centered on the item (best on a plain background; falls back to center crop)',
        'Keep the original shape (no cropping)') ([array]::IndexOf($shapes, [string]$s.Shape)))]
    $s.AutoUpright = (Read-Choice "Turn upside-down or sideways photos upright by reading the text on the item? (Fixes photos taken looking straight down.)" @('Yes', 'No') $(if ($s.AutoUpright) { 0 } else { 1 })) -eq 0
    $s.Border = (Read-Choice "Add a small white border?" @('No', 'Yes') $(if ($s.Border) { 1 } else { 0 })) -eq 1
    $nameChoice = Read-Choice "File names?" @('Use the folder name, e.g. "Blue_Hoodie_01.jpg" (generic folders like Downloads become item_01.jpg)',
        'Always item_01.jpg, item_02.jpg ...', 'Type my own prefix') $(if ($s.Prefix -eq 'item') { 1 } elseif ($s.Prefix) { 2 } else { 0 })
    switch ($nameChoice) {
        0 { $s.Prefix = '' }
        1 { $s.Prefix = 'item' }
        2 {
            $p = Read-Host "Prefix (letters and numbers, e.g. listing)"
            $s.Prefix = ($p.Trim() -replace '[\s.]+', '_' -replace '[^\p{L}\p{Nd}_-]', '')
            if (-not $s.Prefix) { $s.Prefix = 'item' }
        }
    }
    $null = New-Item -ItemType Directory -Force -Path (Split-Path $SettingsFile)
    ($s | ConvertTo-Json) | Set-Content -LiteralPath $SettingsFile -Encoding UTF8
    Write-Host ""
    Write-Host "Saved. $(Format-Settings $s)"
    exit 0
}

# Command-line options win over saved settings.
$cfg = Get-Settings
if ($PSBoundParameters.ContainsKey('NoBrighten')) { $cfg.Brighten = -not $NoBrighten }
if ($PSBoundParameters.ContainsKey('NoAutoUpright')) { $cfg.AutoUpright = -not $NoAutoUpright }
if ($PSBoundParameters.ContainsKey('Size')) { $cfg.Size = $Size }
if ($AutoCrop) { $cfg.Shape = 'item' }
if ($KeepAspect) { $cfg.Shape = $(if ($AutoCrop) { 'item-original' } else { 'original' }) }
if ($PSBoundParameters.ContainsKey('Border')) { $cfg.Border = [bool]$Border }
if ($PSBoundParameters.ContainsKey('Prefix')) { $cfg.Prefix = $Prefix }

# ---------------------------------------------------------------- image code ----------
if (-not ('PhotoPrep' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class PhotoPrep {
    // BGRA pixels (straight alpha) -> 24-bit bitmap; transparent areas become white.
    public static Bitmap FromBgra(byte[] px, int w, int h) {
        var bmp = new Bitmap(w, h, PixelFormat.Format24bppRgb);
        var d = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);
        var row = new byte[d.Stride];
        for (int y = 0; y < h; y++) {
            int s = y * w * 4;
            for (int x = 0; x < w; x++, s += 4) {
                int b = px[s], g = px[s + 1], r = px[s + 2], a = px[s + 3];
                if (a < 255) {
                    b = (b * a + 255 * (255 - a)) / 255;
                    g = (g * a + 255 * (255 - a)) / 255;
                    r = (r * a + 255 * (255 - a)) / 255;
                }
                row[x * 3] = (byte)b; row[x * 3 + 1] = (byte)g; row[x * 3 + 2] = (byte)r;
            }
            Marshal.Copy(row, 0, IntPtr.Add(d.Scan0, y * d.Stride), d.Stride);
        }
        bmp.UnlockBits(d);
        return bmp;
    }

    // Fallback loader (GDI+): copies onto a white 24-bit canvas and applies the EXIF orientation.
    public static Bitmap FromGdi(Image img) {
        var bmp = new Bitmap(img.Width, img.Height, PixelFormat.Format24bppRgb);
        using (var g = Graphics.FromImage(bmp)) { g.Clear(Color.White); g.DrawImage(img, 0, 0, img.Width, img.Height); }
        int o = 1;
        foreach (int id in img.PropertyIdList) if (id == 0x0112) { o = BitConverter.ToUInt16(img.GetPropertyItem(id).Value, 0); }
        RotateFlipType[] map = { RotateFlipType.RotateNoneFlipNone, RotateFlipType.RotateNoneFlipNone, RotateFlipType.RotateNoneFlipX,
            RotateFlipType.Rotate180FlipNone, RotateFlipType.Rotate180FlipX, RotateFlipType.Rotate90FlipX,
            RotateFlipType.Rotate90FlipNone, RotateFlipType.Rotate270FlipX, RotateFlipType.Rotate270FlipNone };
        if (o >= 2 && o <= 8) bmp.RotateFlip(map[o]);
        return bmp;
    }

    static byte[] Bytes(Bitmap b, out int stride) {
        var d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
        stride = d.Stride;
        var raw = new byte[d.Stride * b.Height];
        Marshal.Copy(d.Scan0, raw, 0, raw.Length);
        b.UnlockBits(d);
        return raw;
    }

    static void PutBytes(Bitmap b, byte[] raw) {
        var d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);
        Marshal.Copy(raw, 0, d.Scan0, raw.Length);
        b.UnlockBits(d);
    }

    static double Median(List<double> v) { v.Sort(); return v.Count == 0 ? 0 : v[v.Count / 2]; }

    // Looks for an item on a plain (even if unevenly lit) background. Returns its bounding box in
    // full-size pixels, or Rectangle.Empty with a reason when detection isn't reliable.
    public static Rectangle FindItem(Bitmap src, out string why) {
        why = "";
        double scale = Math.Min(1.0, 400.0 / Math.Max(src.Width, src.Height));
        int w = Math.Max(1, (int)Math.Round(src.Width * scale)), h = Math.Max(1, (int)Math.Round(src.Height * scale));
        byte[] p; int stride;
        using (var small = Resample(src, new Rectangle(0, 0, src.Width, src.Height), w, h)) {
            p = Bytes(small, out stride);
        }
        int n = w * h;
        var L = new double[n]; var Cb = new double[n]; var Cr = new double[n];
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            int i = y * stride + x * 3; double b = p[i], gg = p[i + 1], r = p[i + 2];
            int k = y * w + x;
            L[k] = 0.299 * r + 0.587 * gg + 0.114 * b;
            Cb[k] = b - L[k]; Cr[k] = r - L[k];
        }
        // Border ring = background sample.
        int ring = Math.Max(2, (int)Math.Round(0.04 * Math.Min(w, h)));
        var idx = new List<int>();
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++)
            if (x < ring || y < ring || x >= w - ring || y >= h - ring) idx.Add(y * w + x);
        // Fit a plane to the background brightness so a light-to-dark gradient still counts as plain.
        double sxx = 0, sxy = 0, syy = 0, sx = 0, sy = 0, s1 = 0, sl = 0, sxl = 0, syl = 0;
        var cbs = new List<double>(); var crs = new List<double>();
        foreach (int k in idx) {
            double x = k % w, y = k / w, l = L[k];
            sxx += x * x; sxy += x * y; syy += y * y; sx += x; sy += y; s1 += 1; sl += l; sxl += x * l; syl += y * l;
            cbs.Add(Cb[k]); crs.Add(Cr[k]);
        }
        double[] pl = Solve3(new double[,] { { sxx, sxy, sx }, { sxy, syy, sy }, { sx, sy, s1 } }, new double[] { sxl, syl, sl });
        double mcb = Median(cbs), mcr = Median(crs);
        Func<int, bool> fg = k => {
            double x = k % w, y = k / w;
            double dl = Math.Abs(L[k] - (pl[0] * x + pl[1] * y + pl[2]));
            double dc = Math.Sqrt((Cb[k] - mcb) * (Cb[k] - mcb) + (Cr[k] - mcr) * (Cr[k] - mcr));
            return dl > 38 || dc > 16;
        };
        int bgOk = 0;
        foreach (int k in idx) if (!fg(k)) bgOk++;
        if (bgOk < 0.85 * idx.Count) { why = "the background isn't plain"; return Rectangle.Empty; }

        var mask = new bool[n];
        for (int y = 1; y < h - 1; y++) for (int x = 1; x < w - 1; x++) mask[y * w + x] = fg(y * w + x);   // skip the outermost pixel row/column
        // Connected regions; keep the big ones (an item can be in pieces, e.g. a pair of shoes).
        var label = new int[n]; var areas = new List<int>(); var boxes = new List<int[]>();
        var stack = new Stack<int>();
        for (int k0 = 0; k0 < n; k0++) {
            if (!mask[k0] || label[k0] != 0) continue;
            int id = areas.Count + 1, area = 0, x0 = w, y0 = h, x1 = -1, y1 = -1;
            stack.Push(k0); label[k0] = id;
            while (stack.Count > 0) {
                int k = stack.Pop(); area++;
                int x = k % w, y = k / w;
                if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
                if (x > 0 && mask[k - 1] && label[k - 1] == 0) { label[k - 1] = id; stack.Push(k - 1); }
                if (x < w - 1 && mask[k + 1] && label[k + 1] == 0) { label[k + 1] = id; stack.Push(k + 1); }
                if (y > 0 && mask[k - w] && label[k - w] == 0) { label[k - w] = id; stack.Push(k - w); }
                if (y < h - 1 && mask[k + w] && label[k + w] == 0) { label[k + w] = id; stack.Push(k + w); }
            }
            areas.Add(area); boxes.Add(new int[] { x0, y0, x1, y1 });
        }
        int largest = 0;
        foreach (int a in areas) if (a > largest) largest = a;
        if (largest < 0.01 * n) { why = "no item stood out from the background"; return Rectangle.Empty; }
        int bx0 = w, by0 = h, bx1 = -1, by1 = -1, total = 0;
        for (int i = 0; i < areas.Count; i++) {
            if (areas[i] < 0.0015 * n) continue;   // ignore specks, keep small parts (tags, a second earring)
            int[] bb = boxes[i]; total += areas[i];
            bx0 = Math.Min(bx0, bb[0]); by0 = Math.Min(by0, bb[1]); bx1 = Math.Max(bx1, bb[2]); by1 = Math.Max(by1, bb[3]);
        }
        int edges = (bx0 <= 1 ? 1 : 0) + (by0 <= 1 ? 1 : 0) + (bx1 >= w - 2 ? 1 : 0) + (by1 >= h - 2 ? 1 : 0);
        if (edges >= 3 || (bx1 - bx0 + 1) * (by1 - by0 + 1) > 0.92 * n) { why = "the item fills the photo"; return Rectangle.Empty; }
        return new Rectangle((int)(bx0 / scale), (int)(by0 / scale),
            (int)Math.Ceiling((bx1 - bx0 + 1) / scale), (int)Math.Ceiling((by1 - by0 + 1) / scale));
    }

    static double[] Solve3(double[,] a, double[] b) {
        double det = Det(a);
        if (Math.Abs(det) < 1e-9) return new double[] { 0, 0, b[2] / Math.Max(1, a[2, 2]) };
        var r = new double[3];
        for (int c = 0; c < 3; c++) {
            var m = (double[,])a.Clone();
            for (int i = 0; i < 3; i++) m[i, c] = b[i];
            r[c] = Det(m) / det;
        }
        return r;
    }
    static double Det(double[,] m) {
        return m[0, 0] * (m[1, 1] * m[2, 2] - m[1, 2] * m[2, 1]) - m[0, 1] * (m[1, 0] * m[2, 2] - m[1, 2] * m[2, 0])
             + m[0, 2] * (m[1, 0] * m[2, 1] - m[1, 1] * m[2, 0]);
    }

    // Crop rectangle with the given aspect (w/h). With an item box: frame the item with some space
    // around it, without zooming in so far that the photo would have to be enlarged.
    public static Rectangle CropRect(int W, int H, Rectangle item, double aspect, int outW) {
        double maxW = Math.Min(W, H * aspect), cw, cx, cy;
        if (item.IsEmpty) { cw = maxW; cx = W / 2.0; cy = H / 2.0; }
        else {
            cw = Math.Max(item.Width * 1.25, item.Height * 1.25 * aspect);
            cw = Math.Max(cw, Math.Max(outW * 0.9, maxW * 0.4));
            cw = Math.Min(cw, maxW);
            cx = item.X + item.Width / 2.0; cy = item.Y + item.Height / 2.0;
        }
        int iw = (int)Math.Floor(cw), ih = (int)Math.Min(H, Math.Floor(cw / aspect));
        int x = (int)Math.Round(cx - iw / 2.0), y = (int)Math.Round(cy - ih / 2.0);
        x = Math.Max(0, Math.Min(W - iw, x)); y = Math.Max(0, Math.Min(H - ih, y));
        return new Rectangle(x, y, iw, ih);
    }

    // Draws the crop into a new bitmap of the given size with high-quality resampling.
    public static Bitmap Resample(Bitmap src, Rectangle crop, int w, int h) {
        var dst = new Bitmap(w, h, PixelFormat.Format24bppRgb);
        using (var g = Graphics.FromImage(dst))
        using (var ia = new ImageAttributes()) {
            ia.SetWrapMode(WrapMode.TileFlipXY);   // no dark fringe at the edges
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.CompositingQuality = CompositingQuality.HighQuality;
            g.DrawImage(src, new Rectangle(0, 0, w, h), crop.X, crop.Y, crop.Width, crop.Height, GraphicsUnit.Pixel, ia);
        }
        return dst;
    }

    // Gentle auto brightness/contrast. One tone curve applied equally to R, G and B, so grays stay
    // gray and colors keep their hue. Dark photos get lifted more, well-lit photos barely change.
    public static string Enhance(Bitmap b) {
        int stride; byte[] raw = Bytes(b, out stride);
        var hist = new long[256]; long total = 0;
        for (int y = 0; y < b.Height; y++) for (int x = 0; x < b.Width; x++) {
            int i = y * stride + x * 3;
            hist[(raw[i] * 29 + raw[i + 1] * 150 + raw[i + 2] * 77) >> 8]++; total++;
        }
        Func<double, double> pct = q => {
            long target = (long)(q * total), acc = 0;
            for (int v = 0; v < 256; v++) { acc += hist[v]; if (acc > target) return v; }
            return 255;
        };
        double lo = pct(0.005), hi = pct(0.995), med = pct(0.5);
        double black = Math.Min(lo, 10.0) * 0.8;            // remove a little haze, never crush shadows
        double white = Math.Max(hi, 255.0 / 1.8);           // stretch highlights by at most 1.8x (only very dark photos need that)
        if (white - black < 60) white = black + 60;
        double m = Math.Max(0.02, Math.Min(1.0, (med - black) / (white - black)));
        double gamma = 1.0, targetMid = 0.46;
        if (m < targetMid) gamma = Math.Max(0.58, Math.Log(targetMid) / Math.Log(m));
        const double contrast = 0.10;
        var lut = new byte[256];
        for (int v = 0; v < 256; v++) {
            double t = Math.Max(0, Math.Min(1, (v - black) / (white - black)));
            t = Math.Pow(t, gamma);
            double s = t * t * (3 - 2 * t);
            t = t + contrast * (s - t);
            lut[v] = (byte)Math.Max(0, Math.Min(255, Math.Round(t * 255)));
        }
        for (int y = 0; y < b.Height; y++) {
            int i = y * stride;
            for (int x = 0; x < b.Width * 3; x++) raw[i + x] = lut[raw[i + x]];
        }
        PutBytes(b, raw);
        return string.Format("median {0}->{1}, black {2:0}, white {3:0}, gamma {4:0.00}", med, lut[(int)med], black, white, gamma);
    }

    // Puts the picture on a white canvas (for the border option).
    public static Bitmap OnWhite(Bitmap content, int w, int h) {
        var dst = new Bitmap(w, h, PixelFormat.Format24bppRgb);
        using (var g = Graphics.FromImage(dst)) {
            g.Clear(Color.White);
            g.DrawImageUnscaled(content, (w - content.Width) / 2, (h - content.Height) / 2);
        }
        return dst;
    }

    // A freshly created bitmap has no metadata, so the saved JPG carries no EXIF/GPS/camera data.
    public static void SaveJpeg(Bitmap b, string path, long quality) {
        ImageCodecInfo codec = null;
        foreach (var c in ImageCodecInfo.GetImageEncoders()) if (c.FormatID == ImageFormat.Jpeg.Guid) codec = c;
        using (var ep = new EncoderParameters(1)) {
            ep.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, quality);
            b.Save(path, codec, ep);
        }
    }
}
'@
}

# ---------------------------------------------------------------- decoding ----------
# Windows' own image engine: reads JPG/PNG/HEIC/WebP, applies the EXIF rotation and converts
# phone color profiles (e.g. iPhone Display P3) to standard sRGB so colors look right online.
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
function Wait-Op($op, [Type]$t) { $task = $asTask.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait() | Out-Null; $task.Result }

$HeifDecoder = @([Windows.Graphics.Imaging.BitmapDecoder]::GetDecoderInformationEnumerator() |
    Where-Object { $_.FileExtensions -contains '.heic' }).Count -gt 0

function Read-Photo([string]$file) {
    # Read the file into memory (read-only) and close it straight away; the original is never written to.
    $bytes = [System.IO.File]::ReadAllBytes($file)
    $ms = New-Object System.IO.MemoryStream(, $bytes)
    try {
        $ras = [System.IO.WindowsRuntimeStreamExtensions]::AsRandomAccessStream($ms)
        $dec = Wait-Op ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($ras)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $pd = Wait-Op ($dec.GetPixelDataAsync([Windows.Graphics.Imaging.BitmapPixelFormat]::Bgra8,
                [Windows.Graphics.Imaging.BitmapAlphaMode]::Straight, (New-Object Windows.Graphics.Imaging.BitmapTransform),
                [Windows.Graphics.Imaging.ExifOrientationMode]::RespectExifOrientation,
                [Windows.Graphics.Imaging.ColorManagementMode]::ColorManageToSRgb)) ([Windows.Graphics.Imaging.PixelDataProvider])
        $px = $pd.DetachPixelData()
        return [PhotoPrep]::FromBgra($px, [int]$dec.OrientedPixelWidth, [int]$dec.OrientedPixelHeight)
    } catch {
        $ext = [IO.Path]::GetExtension($file).ToLower()
        if ($ext -eq '.heic' -or $ext -eq '.heif') { throw }   # GDI+ can't read HEIC either
        $ms.Position = 0
        $img = [System.Drawing.Image]::FromStream($ms)
        try { return [PhotoPrep]::FromGdi($img) } finally { $img.Dispose() }
    } finally { $ms.Dispose() }
}

# HEIC needs two free-standing Windows add-ons: HEIF Image Extensions and HEVC Video Extensions.
$script:HevcInstalled = $null
# ---------------------------------------------------------------- auto-upright ----------
# A phone held flat (shooting straight down at a table) can't tell which way is up, so it often
# saves the photo upside down or sideways with no rotation tag to fix. Text on the item only reads
# properly one way up, so Windows' built-in text recognition (OCR) is tried at all four turns.
# Upside-down text comes out as junk like "SIHOdS", so only plausible words are counted.
# Sideways turns need much stronger evidence, because spines of stacked items carry sideways text.
$script:Ocr = $null; $script:OcrTried = $false
function Get-OcrEngine {
    if (-not $script:OcrTried) {
        $script:OcrTried = $true
        try {
            $null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
            $script:Ocr = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
        } catch { $script:Ocr = $null }
    }
    $script:Ocr
}

function Get-WordScore([System.Drawing.Bitmap]$bmp) {
    $ms = New-Object System.IO.MemoryStream
    try {
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Bmp); $ms.Position = 0
        $ras = [System.IO.WindowsRuntimeStreamExtensions]::AsRandomAccessStream($ms)
        $dec = Wait-Op ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($ras)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $sb = Wait-Op ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
        $res = Wait-Op ((Get-OcrEngine).RecognizeAsync($sb)) ([Windows.Media.Ocr.OcrResult])
        $score = 0
        foreach ($line in $res.Lines) {
            foreach ($w in $line.Words) {
                $t = $w.Text
                # ABC, Abc, abc or CamelCase, with a vowel. Mirrored junk mixes case oddly and is skipped.
                if (($t -cmatch '^([A-Z]{3,}|[A-Z][a-z]{2,}|[a-z]{3,}|[A-Z][a-z]+[A-Z][a-z]+)$') -and ($t -match '[aeiouyAEIOUY]')) { $score += $t.Length }
            }
        }
        $score
    } finally { $ms.Dispose() }
}

# Returns 0, 90, 180 or 270: the clockwise turn that makes the photo upright (0 = leave it).
function Get-UprightTurn([System.Drawing.Bitmap]$src) {
    if (-not (Get-OcrEngine)) { return 0 }
    $s = [math]::Min(1.0, 2000.0 / [math]::Max($src.Width, $src.Height))
    $w = [int][math]::Round($src.Width * $s); $h = [int][math]::Round($src.Height * $s)
    $small = New-Object System.Drawing.Bitmap($src, $w, $h)   # plain (sharper) resize reads text better than the smooth one
    $sc = @{}
    try {
        foreach ($t in 0, 90, 180, 270) {
            $b = $small.Clone()
            try { if ($t) { $b.RotateFlip([System.Drawing.RotateFlipType]("Rotate{0}FlipNone" -f $t)) }; $sc[$t] = Get-WordScore $b }
            finally { $b.Dispose() }
        }
    } finally { $small.Dispose() }
    Write-Verbose ("upright scores 0:{0} 90:{1} 180:{2} 270:{3}" -f $sc[0], $sc[90], $sc[180], $sc[270])
    if ($sc[180] -ge 12 -and $sc[180] -ge 1.75 * $sc[0] + 4) { return 180 }
    $vmax = [math]::Max($sc[90], $sc[270]); $vmin = [math]::Min($sc[90], $sc[270])
    if (($sc[0] + $sc[180]) -le 8 -and $vmax -ge 45 -and $vmax -ge 2.5 * $vmin) { if ($sc[90] -gt $sc[270]) { return 90 } else { return 270 } }
    0
}

function Test-Hevc {
    $VerbosePreference = 'SilentlyContinue'
    if ($null -eq $script:HevcInstalled) {
        try { $script:HevcInstalled = @(Get-AppxPackage -Name 'Microsoft.HEVCVideoExtension*' -ErrorAction Stop -Verbose:$false).Count -gt 0 }
        catch { $script:HevcInstalled = $true }   # can't tell; don't blame the codec
    }
    $script:HevcInstalled
}

# ---------------------------------------------------------------- helpers ----------
function Get-Prefix([string]$folder) {
    if ($cfg.Prefix) { return $cfg.Prefix }
    $name = Split-Path $folder -Leaf
    $generic = '^(dcim|camera|camera roll|pictures|my pictures|saved pictures|photos|my photos|images|downloads|desktop|documents|' +
               'screenshots|new folder( \(\d+\))?|icloud photos|onedrive|google photos|temp|tmp|uploads|import|imports|' +
               '\d{3}[a-z_]*|\d{4}([-_. ]\d{1,2}){0,2})$'
    if (-not $name -or $name -match ':' -or $name -match $generic) { return 'item' }
    # Letters, digits, - and _ only: safe for every upload form.
    $clean = ($name -replace '[\s.]+', '_' -replace '[^\p{L}\p{Nd}_-]', '' -replace '_{2,}', '_').Trim('_-')
    if ($clean.Length -gt 40) { $clean = $clean.Substring(0, 40).TrimEnd('_. ') }
    if (-not $clean) { 'item' } else { $clean }
}

function Get-OutFolder([string]$folder) {
    $out = Join-Path $folder $OutName
    $n = 2
    while ((Test-Path -LiteralPath $out) -and @(Get-ChildItem -LiteralPath $out -Force).Count -gt 0) {
        $out = Join-Path $folder "$OutName $n"; $n++
    }
    $out
}

function Test-IsOutFolder([string]$folder) { (Split-Path $folder -Leaf) -match '^Ready to List( \d+)?$' }

function Get-SortKey([string]$name) { [regex]::Replace($name, '\d+', { param($m) $m.Value.PadLeft(12, '0') }) }

# ---------------------------------------------------------------- gather work ----------
if (-not $Path -or $Path.Count -eq 0) {
    Write-Host "Drag a folder of photos (or some photos) onto 'Prep Listing Photos.bat'."
    exit 1
}
# A typed path with spaces and no quotes arrives in pieces; glue it back together.
$items = @($Path | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim().Trim('"') })
if (($items | Where-Object { -not (Test-Path -LiteralPath $_) }) -and (Test-Path -LiteralPath ($items -join ' '))) { $items = @($items -join ' ') }

$jobs = New-Object System.Collections.ArrayList     # each: @{ Folder; Files }
$skipped = New-Object System.Collections.ArrayList  # each: @{ Name; Reason }
$looseFiles = [ordered]@{}

function Add-FolderJob([string]$dir) {
    $files = @(Get-ChildItem -LiteralPath $dir -File -Force | Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::Hidden) })
    $photos = @($files | Where-Object { $PhotoExt -contains $_.Extension.ToLower() } | Sort-Object { Get-SortKey $_.Name })
    foreach ($f in $files) {
        if ($PhotoExt -notcontains $f.Extension.ToLower()) { $null = $skipped.Add(@{ Name = $f.Name; Reason = "not a photo ($($f.Extension))" }) }
    }
    if ($photos.Count) { $null = $jobs.Add(@{ Folder = $dir; Files = $photos }) }
    $photos.Count
}

foreach ($p in $items) {
    if (-not (Test-Path -LiteralPath $p)) { $null = $skipped.Add(@{ Name = $p; Reason = "not found" }); continue }
    $it = Get-Item -LiteralPath $p -Force
    if ($it.PSIsContainer) {
        if (Test-IsOutFolder $it.FullName) {
            $null = $skipped.Add(@{ Name = $it.Name; Reason = "this is already a '$OutName' folder (drag the folder with the original photos instead)" }); continue
        }
        $found = Add-FolderJob $it.FullName
        # A folder of item folders: each subfolder becomes its own listing.
        foreach ($sub in @(Get-ChildItem -LiteralPath $it.FullName -Directory | Where-Object { -not (Test-IsOutFolder $_.FullName) } | Sort-Object { Get-SortKey $_.Name })) {
            $found += Add-FolderJob $sub.FullName
        }
        if ($found -eq 0) { $null = $skipped.Add(@{ Name = $it.Name; Reason = "no photos found in this folder" }) }
    } elseif ($PhotoExt -contains $it.Extension.ToLower()) {
        if (Test-IsOutFolder $it.DirectoryName) { $null = $skipped.Add(@{ Name = $it.Name; Reason = "already in a '$OutName' folder" }); continue }
        if (-not $looseFiles.Contains($it.DirectoryName)) { $looseFiles[$it.DirectoryName] = New-Object System.Collections.ArrayList }
        $null = $looseFiles[$it.DirectoryName].Add($it)
    } else {
        $null = $skipped.Add(@{ Name = $it.Name; Reason = "not a photo ($($it.Extension))" })
    }
}
foreach ($dir in $looseFiles.Keys) { $null = $jobs.Add(@{ Folder = $dir; Files = @($looseFiles[$dir] | Sort-Object { Get-SortKey $_.Name }) }) }

# ---------------------------------------------------------------- process ----------
Write-Host (Format-Settings $cfg)
$done = 0; $outFolders = @(); $heicHelp = $false; $notes = @(); $ocrNoteShown = $false
foreach ($job in $jobs) {
    $namePrefix = Get-Prefix $job.Folder
    $outDir = Get-OutFolder $job.Folder
    $digits = [math]::Max(2, ([string]$job.Files.Count).Length)
    $num = 0
    Write-Host ""
    Write-Host "$($job.Folder)  ($($job.Files.Count) photo$(if ($job.Files.Count -ne 1) {'s'}))"
    foreach ($f in $job.Files) {
        $src = $null; $content = $null; $final = $null; $turnedLabel = ''
        try {
            try { $src = Read-Photo $f.FullName }
            catch {
                $ext = $f.Extension.ToLower()
                if ($ext -eq '.heic' -or $ext -eq '.heif') {
                    if (-not $HeifDecoder) { $heicHelp = $true; throw "this PC can't open HEIC (iPhone) photos yet - see the HEIC note below" }
                    if (-not (Test-Hevc)) { $heicHelp = $true; throw "this PC is missing 'HEVC Video Extensions', needed for HEIC (iPhone) photos - see the HEIC note below" }
                    throw "Windows couldn't open this HEIC photo - the file may be damaged"
                }
                throw "couldn't open it - the file may be damaged or not really a photo"
            }
            if ($cfg.AutoUpright) {
                if (-not (Get-OcrEngine)) {
                    if (-not $ocrNoteShown) { $notes += "Auto-upright is off: this PC has no Windows text-recognition language installed."; $ocrNoteShown = $true }
                } else {
                    $turn = 0
                    try { $turn = Get-UprightTurn $src } catch { Write-Verbose "upright check failed: $($_.Exception.Message)" }
                    if ($turn) {
                        $src.RotateFlip([System.Drawing.RotateFlipType]("Rotate{0}FlipNone" -f $turn))
                        $what = if ($turn -eq 180) { 'was upside down' } else { 'was sideways' }
                        $notes += "$($f.Name): $what, turned upright (read the text on the item)"
                        $turnedLabel = "  (turned upright)"
                    }
                }
            }
            $W = $src.Width; $H = $src.Height
            $keep = $cfg.Shape -like '*original'
            $aspect = if ($keep) { $W / $H } else { 1.0 }
            $targetSize = [int]$cfg.Size
            if ($aspect -ge 1) { $outW = $targetSize; $outH = [int][math]::Round($targetSize / $aspect) } else { $outH = $targetSize; $outW = [int][math]::Round($targetSize * $aspect) }

            $itemBox = [System.Drawing.Rectangle]::Empty
            $why = ''
            if ($cfg.Shape -like 'item*') {
                $itemBox = [PhotoPrep]::FindItem($src, [ref]$why)
                if ($itemBox.IsEmpty) { $notes += "$($f.Name): used a center crop because $why" }
            }
            $crop = [PhotoPrep]::CropRect($W, $H, $itemBox, $aspect, $outW)
            # Never enlarge a small photo (it would only get blurry).
            if ($crop.Width -lt $outW) {
                $notes += "$($f.Name): photo is small ($W x $H), saved at $($crop.Width) px instead of $outW"
                $outW = $crop.Width; $outH = $crop.Height
            }
            $pad = if ($cfg.Border) { [int][math]::Round([math]::Max($outW, $outH) * 0.03) } else { 0 }
            $content = [PhotoPrep]::Resample($src, $crop, $outW - 2 * $pad, $outH - 2 * $pad)
            if ($cfg.Brighten) { Write-Verbose "$($f.Name): $([PhotoPrep]::Enhance($content))" }
            $final = if ($pad) { [PhotoPrep]::OnWhite($content, $outW, $outH) } else { $content }

            if (-not (Test-Path -LiteralPath $outDir)) { $null = New-Item -ItemType Directory -Path $outDir }
            $num++
            $fileName = "{0}_{1}.jpg" -f $namePrefix, ([string]$num).PadLeft($digits, '0')
            [PhotoPrep]::SaveJpeg($final, (Join-Path $outDir $fileName), $Quality)
            Write-Host ("  {0,-34} -> {1}{2}" -f $f.Name, $fileName, $turnedLabel)
            $done++
        } catch {
            $msg = $_.Exception.Message
            if ($_.Exception.InnerException) { $msg = $_.Exception.InnerException.Message }
            $null = $skipped.Add(@{ Name = $f.Name; Reason = $msg })
            Write-Host ("  {0,-34}    skipped: {1}" -f $f.Name, $msg)
        } finally {
            if ($final -and $final -ne $content) { $final.Dispose() }
            if ($content) { $content.Dispose() }
            if ($src) { $src.Dispose() }
        }
    }
    if ($num -gt 0) { $outFolders += $outDir }
    [GC]::Collect()
}

# ---------------------------------------------------------------- summary ----------
Write-Host ""
Write-Host "==================== Summary ===================="
Write-Host ("{0} photo{1} done, {2} skipped." -f $done, $(if ($done -ne 1) { 's' }), $skipped.Count)
foreach ($o in $outFolders) { Write-Host "Saved in: $o" }
if ($skipped.Count) {
    Write-Host ""
    Write-Host "Skipped:"
    foreach ($s in $skipped) { Write-Host "  - $($s.Name): $($s.Reason)" }
}
if ($notes.Count) {
    Write-Host ""
    Write-Host "Notes:"
    foreach ($n in $notes) { Write-Host "  - $n" }
}
if ($heicHelp) {
    Write-Host ""
    Write-Host "HEIC note: HEIC is the iPhone photo format. Windows needs two add-ons from the Microsoft Store"
    Write-Host "to open it. Open the Store app, search for each name and install it:"
    Write-Host ("  1. 'HEIF Image Extensions' (free){0}" -f $(if ($HeifDecoder) { '  - already installed on this PC' } else { '' }))
    Write-Host "  2. 'HEVC Video Extensions' (Microsoft charges `$0.99; some PCs already have it)"
    Write-Host "  Then run this tool again on the same folder."
    Write-Host "  Or skip HEIC: on the iPhone go to Settings > Camera > Formats > Most Compatible (new photos"
    Write-Host "  are saved as JPG), or Settings > Apps > Photos > Transfer to Mac or PC > Automatic."
}
if ($done -gt 0) { Write-Host ""; Write-Host "Your original photos were not changed. GPS location and other hidden photo data were removed from the new copies." }
if ($done -eq 0 -and $skipped.Count -gt 0) { exit 2 }
