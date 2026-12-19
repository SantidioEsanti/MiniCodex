namespace MiniCodex.Core.Services;

public class PreviewGeneratorOptions
{
    public int Width { get; set; } = 256;
    public int Height { get; set; } = 256;
    public float PitchDegrees { get; set; } = 15f;
    // 180 — начальный ракурс лицом к камере (3D-печать смотрит в −Y после Z→Y конверсии).
    public float[] YawDegrees { get; set; } = { 180f, 270f, 0f, 90f };
}