using MiniCodex.Core.Models;

namespace MiniCodex.Core.Services;

public interface IPreviewRenderer
{
    /// <summary>
    /// Рендер меша. zoom=1.0 — модель занимает 80% меньшей стороны; zoom>1 приближает.
    /// </summary>
    byte[] Render(MeshGeometry mesh, int width, int height,
        float yawDegrees, float pitchDegrees, float zoom = 1.0f);
}