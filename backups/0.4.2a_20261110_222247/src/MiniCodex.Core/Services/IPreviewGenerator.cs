namespace MiniCodex.Core.Services;

public interface IPreviewGenerator
{
    /// <summary>
    /// Гарантирует наличие 4 PNG-превью для модели.
    /// Возвращает пути к 4 файлам (0°, 90°, 180°, 270°). null-элементы — если ракурс не удалось сгенерировать.
    /// </summary>
    Task<IReadOnlyList<string?>> EnsurePreviewsAsync(
        string modelId,
        string meshPath,
        DateTime sourceUpdatedAt,
        CancellationToken ct = default);
}