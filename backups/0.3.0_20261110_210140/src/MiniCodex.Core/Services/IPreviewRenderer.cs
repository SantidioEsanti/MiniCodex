using MiniCodex.Core.Models;

namespace MiniCodex.Core.Services;

public interface IPreviewRenderer
{
    /// <summary>
    /// Возвращает PNG-байты рендера меша с заданным поворотом (yaw) и наклоном (pitch).
    /// </summary>
    byte[] Render(MeshGeometry mesh, int width, int height, float yawDegrees, float pitchDegrees);
}