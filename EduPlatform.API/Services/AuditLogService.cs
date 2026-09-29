using EduPlatform.Core.Models;
using EduPlatform.Data.SqlServer;

namespace EduPlatform.API.Services;

public sealed class AuditLogService
{
    private readonly EduDbContext _db;

    public AuditLogService(EduDbContext db)
    {
        _db = db;
    }

    public async Task RecordAsync(
        Guid? actorUserId,
        string action,
        string entityType,
        string entityId,
        string details = "")
    {
        _db.AuditLogs.Add(new AuditLog
        {
            ActorUserId = actorUserId,
            Action = action,
            EntityType = entityType,
            EntityId = entityId,
            Details = details
        });
        await _db.SaveChangesAsync();
    }
}
