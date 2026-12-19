namespace MiniCodex.Core.Services;

public class PreviewGeneratorOptions
{
    public int Width { get; set; } = 384;
    public int Height { get; set; } = 384;
    public float PitchDegrees { get; set; } = 15f;
    public float[] YawDegrees { get; set; } = { 180f, 270f, 0f, 90f };

    // Base supersample. Adaptive per-model based on polygon count (2 / 3 / 4).
    public int BaseSupersample { get; set; } = 2;

    public int PickSupersample(int triangleCount)
    {
        if (triangleCount < 200_000) return 2;
        if (triangleCount < 500_000) return 3;
        return 4;
    }
}