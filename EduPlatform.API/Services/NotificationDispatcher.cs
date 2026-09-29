using EduPlatform.API.Hubs;
using EduPlatform.Core.Models;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;

namespace EduPlatform.API.Services;

public sealed class NotificationDispatcher
{
    private readonly EduDbContext _db;
    private readonly IHubContext<NotificationsHub> _hub;

    public NotificationDispatcher(EduDbContext db, IHubContext<NotificationsHub> hub)
    {
        _db = db;
        _hub = hub;
    }

    public async Task SendAsync(Notification notification)
    {
        var enabled = await _db.Users
            .AsNoTracking()
            .Where(user => user.Id == notification.UserId)
            .Select(user => user.NotificationsEnabled)
            .SingleOrDefaultAsync();
        if (enabled)
        {
            await _hub.Clients.User(notification.UserId.ToString())
                .SendAsync("ReceiveNotification", notification);
        }
    }
}
