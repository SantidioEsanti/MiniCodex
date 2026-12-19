using System;
using System.Collections.Generic;
using Avalonia.Media.Imaging;

namespace MiniCodex.App.Services;

public class BitmapCache
{
    private sealed class CacheEntry
    {
        public string Key = string.Empty;
        public Bitmap Bitmap = null!;
        public long Size;
    }

    private readonly object _lock = new object();
    private readonly Dictionary<string, LinkedListNode<CacheEntry>> _dict = new Dictionary<string, LinkedListNode<CacheEntry>>();
    private readonly LinkedList<CacheEntry> _lru = new LinkedList<CacheEntry>();
    private readonly long _maxSize;
    private long _currentSize;

    public BitmapCache(long maxSizeBytes = 400L * 1024L * 1024L)
    {
        _maxSize = maxSizeBytes;
    }

    public bool TryGet(string key, out Bitmap? bmp)
    {
        lock (_lock)
        {
            if (_dict.TryGetValue(key, out var node))
            {
                _lru.Remove(node);
                _lru.AddFirst(node);
                bmp = node.Value.Bitmap;
                return true;
            }
        }
        bmp = null;
        return false;
    }

    public void Add(string key, Bitmap bitmap)
    {
        if (bitmap == null) return;
        long size = (long)bitmap.PixelSize.Width * bitmap.PixelSize.Height * 4L;

        lock (_lock)
        {
            if (_dict.ContainsKey(key)) return;

            var entry = new CacheEntry { Key = key, Bitmap = bitmap, Size = size };
            var node = _lru.AddFirst(entry);
            _dict[key] = node;
            _currentSize += size;

            while (_currentSize > _maxSize && _lru.Last != null)
            {
                var last = _lru.Last;
                _lru.RemoveLast();
                _dict.Remove(last.Value.Key);
                _currentSize -= last.Value.Size;
                // Do NOT Dispose() here: UI may still reference it. GC will collect.
            }
        }
    }
}