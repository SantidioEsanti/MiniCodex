using System.Numerics;
using Assimp;
using MiniCodex.Core.Models;
using MiniCodex.Core.Services;

namespace MiniCodex.Render.Loaders;

public class AssimpMeshLoader : IMeshLoader, IMeshGeometryLoader
{
    private static readonly HashSet<string> _extensions = new(StringComparer.OrdinalIgnoreCase)
    {
        "stl", "obj", "3mf", "ply"
    };

    public IReadOnlyCollection<string> SupportedExtensions => _extensions;

    public MeshInfo? Load(string filePath)
    {
        var scene = ImportScene(filePath);
        if (scene == null) return null;

        var polygonCount = 0;
        var min = new Vector3D(float.MaxValue, float.MaxValue, float.MaxValue);
        var max = new Vector3D(float.MinValue, float.MinValue, float.MinValue);
        var hasVertices = false;

        foreach (var mesh in scene.Meshes)
        {
            polygonCount += mesh.FaceCount;
            foreach (var v in mesh.Vertices)
            {
                hasVertices = true;
                if (v.X < min.X) min.X = v.X;
                if (v.Y < min.Y) min.Y = v.Y;
                if (v.Z < min.Z) min.Z = v.Z;
                if (v.X > max.X) max.X = v.X;
                if (v.Y > max.Y) max.Y = v.Y;
                if (v.Z > max.Z) max.Z = v.Z;
            }
        }

        if (!hasVertices) return null;
        return new MeshInfo
        {
            PolygonCount = polygonCount,
            FileSizeBytes = new FileInfo(filePath).Length,
            BoundingBoxMin = new[] { min.X, min.Y, min.Z },
            BoundingBoxMax = new[] { max.X, max.Y, max.Z },
        };
    }

    public MeshGeometry? LoadGeometry(string filePath)
    {
        var scene = ImportScene(filePath);
        if (scene == null) return null;

        var allVerts = new List<Vector3>();
        var allIndices = new List<int>();

        foreach (var mesh in scene.Meshes)
        {
            var offset = allVerts.Count;
            foreach (var v in mesh.Vertices) allVerts.Add(new Vector3(v.X, v.Y, v.Z));
            foreach (var face in mesh.Faces)
            {
                if (face.IndexCount < 3) continue;
                // треугольники (Assimp постпроцесс Triangulate уже применён)
                for (int i = 1; i < face.IndexCount - 1; i++)
                {
                    allIndices.Add(offset + face.Indices[0]);
                    allIndices.Add(offset + face.Indices[i]);
                    allIndices.Add(offset + face.Indices[i + 1]);
                }
            }
        }

        if (allVerts.Count == 0 || allIndices.Count == 0) return null;
        return new MeshGeometry { Vertices = allVerts.ToArray(), Indices = allIndices.ToArray() };
    }

    private static Scene? ImportScene(string filePath)
    {
        if (string.IsNullOrWhiteSpace(filePath) || !File.Exists(filePath)) return null;
        try
        {
            using var ctx = new AssimpContext();
            var scene = ctx.ImportFile(filePath, PostProcessSteps.Triangulate | PostProcessSteps.JoinIdenticalVertices);
            return scene != null && scene.HasMeshes ? scene : null;
        }
        catch { return null; }
    }
}