using Microsoft.Data.Sqlite;
using MiniCodex.Data;
using Xunit;

namespace MiniCodex.Tests;

public class DatabaseInitializerTests
{
    [Fact]
    public async Task Initialize_CreatesAllTables_AndSchemaVersion()
    {
        var path = Path.Combine(Path.GetTempPath(), $"minicodex_{Guid.NewGuid()}.db");
        try
        {
            await DatabaseInitializer.InitializeAsync(path);
            Assert.True(File.Exists(path));

            await using var conn = new SqliteConnection($"Data Source={path}");
            await conn.OpenAsync();

            var expected = new[] { "Model","ModelFile","Asset","Tag","ModelTag","Collection","Setting" };
            foreach (var table in expected)
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = "SELECT name FROM sqlite_master WHERE type='table' AND name=$n;";
                cmd.Parameters.AddWithValue("$n", table);
                Assert.Equal(table, await cmd.ExecuteScalarAsync());
            }

            await using var v = conn.CreateCommand();
            v.CommandText = "SELECT value FROM Setting WHERE key='Db.SchemaVersion';";
            Assert.Equal("1", await v.ExecuteScalarAsync());
        }
        finally { try { File.Delete(path); } catch { } }
    }

    [Fact]
    public async Task Initialize_IsIdempotent()
    {
        var path = Path.Combine(Path.GetTempPath(), $"minicodex_{Guid.NewGuid()}.db");
        try
        {
            await DatabaseInitializer.InitializeAsync(path);
            await DatabaseInitializer.InitializeAsync(path);

            await using var conn = new SqliteConnection($"Data Source={path}");
            await conn.OpenAsync();
            await using var v = conn.CreateCommand();
            v.CommandText = "SELECT value FROM Setting WHERE key='Db.SchemaVersion';";
            Assert.Equal("1", await v.ExecuteScalarAsync());
        }
        finally { try { File.Delete(path); } catch { } }
    }
}