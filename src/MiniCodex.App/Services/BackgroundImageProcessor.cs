using System;
using System.IO;
using Avalonia.Media.Imaging;
using MiniCodex.Core.Logging;
using SkiaSharp;

namespace MiniCodex.App.Services;

public static class BackgroundImageProcessor
{
    private const int MaxDimension = 1920;

    public static Bitmap? LoadOrCreateBlurred(string sourcePath, int blurRadius)
    {
        if (string.IsNullOrWhiteSpace(sourcePath) || !File.Exists(sourcePath))
        {
            Log.Warn("[BackgroundImageProcessor] Source not found: " + sourcePath);
            return null;
        }

        try
        {
            var dir = Path.GetDirectoryName(sourcePath) ?? ".";
            var name = Path.GetFileNameWithoutExtension(sourcePath);
            var cachePath = Path.Combine(dir, name + ".blurred" + blurRadius + ".jpg");

            bool cacheValid = File.Exists(cachePath)
                && File.GetLastWriteTimeUtc(cachePath) >= File.GetLastWriteTimeUtc(sourcePath);

            if (!cacheValid)
            {
                if (!GenerateCache(sourcePath, cachePath, blurRadius))
                    return null;
            }

            return new Bitmap(cachePath);
        }
        catch (Exception ex)
        {
            Log.Exception("[BackgroundImageProcessor] Failed for: " + sourcePath, ex);
            return null;
        }
    }

    private static bool GenerateCache(string sourcePath, string cachePath, int blurRadius)
    {
        using var input = SKBitmap.Decode(sourcePath);
        if (input == null)
        {
            Log.Warn("[BackgroundImageProcessor] SKBitmap.Decode failed: " + sourcePath);
            return false;
        }

        int targetW = input.Width;
        int targetH = input.Height;
        int maxSide = Math.Max(targetW, targetH);
        if (maxSide > MaxDimension)
        {
            float scale = (float)MaxDimension / maxSide;
            targetW = Math.Max(1, (int)Math.Round(input.Width * scale));
            targetH = Math.Max(1, (int)Math.Round(input.Height * scale));
        }

        float sigma = blurRadius > 0 ? blurRadius / 2f : 0f;
        int pad = sigma > 0 ? (int)Math.Ceiling(sigma * 3) : 0;
        int paddedW = targetW + 2 * pad;
        int paddedH = targetH + 2 * pad;

        using var padded = SKSurface.Create(new SKImageInfo(paddedW, paddedH, SKColorType.Rgba8888, SKAlphaType.Premul));
        if (padded == null) return false;
        padded.Canvas.Clear(SKColors.Black);

        using var paint = new SKPaint
        {
            FilterQuality = SKFilterQuality.High,
            IsAntialias = true,
        };
        if (sigma > 0)
            paint.ImageFilter = SKImageFilter.CreateBlur(sigma, sigma);

        padded.Canvas.DrawBitmap(input, new SKRect(pad, pad, pad + targetW, pad + targetH), paint);
        padded.Canvas.Flush();

        using var paddedImg = padded.Snapshot();
        if (paddedImg == null) return false;

        using var final = SKSurface.Create(new SKImageInfo(targetW, targetH, SKColorType.Rgba8888, SKAlphaType.Premul));
        if (final == null) return false;
        final.Canvas.DrawImage(paddedImg,
            new SKRect(pad, pad, pad + targetW, pad + targetH),
            new SKRect(0, 0, targetW, targetH));
        final.Canvas.Flush();

        using var finalImg = final.Snapshot();
        if (finalImg == null) return false;

        using var data = finalImg.Encode(SKEncodedImageFormat.Jpeg, 90);
        if (data == null) return false;

        File.WriteAllBytes(cachePath, data.ToArray());
        Log.Info("[BackgroundImageProcessor] Generated cache: " + cachePath + " (" + targetW + "x" + targetH + ", blur=" + blurRadius + ")");
        return true;
    }
}