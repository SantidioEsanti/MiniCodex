namespace MiniCodex.Core.Services;

public class PreviewGeneratorOptions
{
    public int Width { get; set; } = 384;
    public int Height { get; set; } = 384;
    public float PitchDegrees { get; set; } = 15f;
    public float[] YawDegrees { get; set; } = { 180f, 270f, 0f, 90f };

    // Fixed supersample. Adaptive SS caused over-averaging on 1.5M+ poly meshes.
    public int Supersample { get; set; } = 2;
}