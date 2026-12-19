namespace MiniCodex.Core.Services;

public class PreviewGeneratorOptions
{
    public int Width { get; set; } = 384;
    public int Height { get; set; } = 384;
    public float PitchDegrees { get; set; } = 15f;

    // 4 stops over 120deg (180 -> 300). Smoother hover rotation than the old 270deg span.
    public float[] YawDegrees { get; set; } = { 180f, 220f, 260f, 300f };

    public int Supersample { get; set; } = 2;
}