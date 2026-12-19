using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Numerics;
using Assimp;
using MiniCodex.Core.Logging;
using MiniCodex.Core.Models;
using MiniCodex.Core.Services;

namespace MiniCodex.Render.Loaders;

public class AssimpMeshLoader : IMeshLoader, IMeshGeometryLoader
{
    private static readonly HashSet<string> _extensions = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "stl", "obj", "3mf", "ply"
    };

    public IReadOnlyCollection<string> SupportedExtensions => _extensions;

    public MeshInfo? Load(string filePath)
    {
        var sw = Stopwatch.StartNew();
        var scene = ImportScene(filePath);
        if (scene == null)
        {
            Log.Warn("[Assimp] Load null-scene path=" + SafeName(filePath) + " took=" + sw.ElapsedMilliseconds + "ms");
            return null;
        }

        try
        {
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

            if (!hasVertices)
            {
                Log.Warn("[Assimp] Load no-vertices path=" + SafeName(filePath) + " took=" + sw.ElapsedMilliseconds + "ms");
                return null;
            }

            Log.Info("[Assimp] Load ok path=" + SafeName(filePath) + " polys=" + polygonCount + " took=" + sw.ElapsedMilliseconds + "ms mem=" + Log.MemoryMb() + "MB");
            return new MeshInfo
            {
                PolygonCount = polygonCount,
                FileSizeBytes = new FileInfo(filePath).Length,
                BoundingBoxMin = new[] { min.X, min.Y, min.Z },
                BoundingBoxMax = new[] { max.X, max.Y, max.Z },
            };
        }
        catch (Exception ex)
        {
            Log.Exception("[Assimp] Load failed path=" + SafeName(filePath), ex);
            return null;
        }
    }

    public MeshGeometry? LoadGeometry(string filePath)
    {
        var sw = Stopwatch.StartNew();
        var scene = ImportScene(filePath);
        if (scene == null)
        {
            Log.Warn("[Assimp] LoadGeometry null-scene path=" + SafeName(filePath) + " took=" + sw.ElapsedMilliseconds + "ms");
            return null;
        }

        try
        {
            var allVerts = new List<Vector3>();
            var allIndices = new List<int>();

            foreach (var mesh in scene.Meshes)
            {
                var offset = allVerts.Count;
                foreach (var v in mesh.Vertices) allVerts.Add(new Vector3(v.X, v.Y, v.Z));
                foreach (var face in mesh.Faces)
                {
                    if (face.IndexCount < 3) continue;
                    for (int i = 1; i < face.IndexCount - 1; i++)
                    {
                        allIndices.Add(offset + face.Indices[0]);
                        allIndices.Add(offset + face.Indices[i]);
                        allIndices.Add(offset + face.Indices[i + 1]);
                    }
                }
            }

            if (allVerts.Count == 0 || allIndices.Count == 0)
            {
                Log.Warn("[Assimp] LoadGeometry empty path=" + SafeName(filePath) + " verts=" + allVerts.Count + " indices=" + allIndices.Count + " took=" + sw.ElapsedMilliseconds + "ms");
                return null;
            }

            var result = new MeshGeometry { Vertices = allVerts.ToArray(), Indices = allIndices.ToArray() };
            Log.Info("[Assimp] LoadGeometry ok path=" + SafeName(filePath) + " tris=" + result.TriangleCount + " verts=" + result.Vertices.Length + " took=" + sw.ElapsedMilliseconds + "ms mem=" + Log.MemoryMb() + "MB");
            return result;
        }
        catch (Exception ex)
        {
            Log.Exception("[Assimp] LoadGeometry failed path=" + SafeName(filePath), ex);
            return null;
        }
    }

    private static Scene? ImportScene(string filePath)
    {
        if (string.IsNullOrWhiteSpace(filePath) || !File.Exists(filePath)) return null;
        var sw = Stopwatch.StartNew();
        try
        {
            using (var ctx = new AssimpContext())
            {
                var scene = ctx.ImportFile(filePath, PostProcessSteps.Triangulate);
                Log.Info("[Assimp] ImportFile path=" + SafeName(filePath) + " ok=" + (scene != null) + " meshes=" + (scene != null && scene.HasMeshes ? scene.MeshCount : 0) + " took=" + sw.ElapsedMilliseconds + "ms");
                return scene != null && scene.HasMeshes ? scene : null;
            }
        }
        catch (Exception ex)
        {
            Log.Exception("[Assimp] ImportFile failed path=" + SafeName(filePath) + " took=" + sw.ElapsedMilliseconds + "ms", ex);
            return null;
        }
    }

    private static string SafeName(string filePath)
    {
        try { return Path.GetFileName(filePath) ?? filePath; } catch { return filePath; }
    }
}