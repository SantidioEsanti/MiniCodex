namespace MiniCodex.Core.Services;

public class PreviewGeneratorOptions
{
    public int Width { get; set; } = 256;
    public int Height { get; set; } = 256;
    public float PitchDegrees { get; set; } = 15f;
    public float[] YawDegrees { get; set; } = { 180f, 270f, 0f, 90f };
    public int Supersample { get; set; } = 3;
}