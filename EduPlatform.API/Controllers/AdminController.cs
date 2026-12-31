using EduPlatform.Core.Models;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Text;
using EduPlatform.API.Services;

namespace EduPlatform.API.Controllers;

[ApiController]
[Route("api/admin")]
[Authorize(Roles = "Admin")]
public class AdminController : ControllerBase
{
    private readonly EduDbContext _db;
    private readonly AuditLogService? _audit;
    private readonly Microsoft.Extensions.Caching.Memory.IMemoryCache? _accountCache;

    public AdminController(EduDbContext db, AuditLogService? audit = null,
        Microsoft.Extensions.Caching.Memory.IMemoryCache? accountCache = null)
    {
        _db = db;
        _audit = audit;
        _accountCache = accountCache;
    }

    [HttpGet("users")]
    public async Task<IActionResult> GetUsers()
    {
        return Ok(await _db.Users
            .AsNoTracking()
            .OrderByDescending(user => user.CreatedAt)
            .Select(user => new
            {
                user.Id,
                user.Email,
                user.FirstName,
                user.LastName,
                Role = user.Role.ToString(),
                user.CreatedAt,
                user.IsSuspended
            })
            .ToListAsync());
    }

    [HttpGet("overview")]
    public async Task<IActionResult> GetOverview()
    {
        var recentThreshold = DateTime.UtcNow.AddDays(-30);
        return Ok(new
        {
            users = await _db.Users.CountAsync(),
            activeUsers = await _db.Users.CountAsync(user => !user.IsSuspended),
            suspendedUsers = await _db.Users.CountAsync(user => user.IsSuspended),
            students = await _db.Users.CountAsync(user => user.Role == UserRole.Student),
            instructors = await _db.Users.CountAsync(user => user.Role == UserRole.Instructor),
            courses = await _db.Courses.CountAsync(),
            publishedCourses = await _db.Courses.CountAsync(course => course.IsPublished),
            pendingCourses = await _db.Courses.CountAsync(course => course.Status == CourseStatus.PendingReview),
            modules = await _db.Modules.CountAsync(),
            enrollments = await _db.Enrollments.CountAsync(),
            recentEnrollments = await _db.Enrollments.CountAsync(
                enrollment => enrollment.EnrolledAt >= recentThreshold),
            questions = await _db.Questions.CountAsync()
        });
    }

    [HttpGet("analytics")]
    public async Task<IActionResult> GetAnalytics()
    {
        var since = DateTime.UtcNow.AddDays(-30);
        var topCourses = await _db.Courses
            .AsNoTracking()
            .Where(course => course.IsPublished && !course.IsArchived)
            .OrderByDescending(course => course.Enrollments.Count)
            .Take(5)
            .Select(course => new
            {
                course.Id,
                course.Title,
                enrollments = course.Enrollments.Count,
                reviews = _db.CourseReviews.Count(review => review.CourseId == course.Id),
                averageRating = _db.CourseReviews
                    .Where(review => review.CourseId == course.Id)
                    .Select(review => (double?)review.Rating)
                    .Average() ?? 0
            })
            .ToListAsync();

        return Ok(new
        {
            users = await _db.Users.CountAsync(),
            activeUsers = await _db.Users.CountAsync(user => !user.IsSuspended),
            courses = await _db.Courses.CountAsync(course => !course.IsArchived),
            publishedCourses = await _db.Courses.CountAsync(course => course.IsPublished && !course.IsArchived),
            enrollments = await _db.Enrollments.CountAsync(),
            recentEnrollments = await _db.Enrollments.CountAsync(enrollment => enrollment.EnrolledAt >= since),
            reviews = await _db.CourseReviews.CountAsync(),
            averageRating = await _db.CourseReviews.Select(review => (double?)review.Rating).AverageAsync() ?? 0,
            completedModules = await _db.ModuleProgresses.CountAsync(progress => progress.IsCompleted),
            topCourses
        });
    }

    [HttpGet("audit-logs")]
    public async Task<IActionResult> GetAuditLogs([FromQuery] int page = 1, [FromQuery] int pageSize = 50)
    {
        page = Math.Max(1, page);
        pageSize = Math.Clamp(pageSize, 1, 100);
        var query = _db.AuditLogs.AsNoTracking().OrderByDescending(log => log.CreatedAt);
        var total = await query.CountAsync();
        var logs = await query.Skip((page - 1) * pageSize).Take(pageSize)
            .Select(log => new
            {
                log.Id,
                log.ActorUserId,
                actor = _db.Users
                    .Where(user => log.ActorUserId != null && user.Id == log.ActorUserId)
                    .Select(user => new { user.FirstName, user.LastName, user.Email })
                    .FirstOrDefault(),
                log.Action,
                log.EntityType,
                log.EntityId,
                log.Details,
                log.CreatedAt
            })
            .ToListAsync();
        return Ok(new { page, pageSize, total, items = logs });
    }

    [HttpGet("reviews")]
    public async Task<IActionResult> GetReviews()
    {
        return Ok(await _db.CourseReviews
            .AsNoTracking()
            .Include(review => review.Course)
            .Include(review => review.User)
            .OrderByDescending(review => review.CreatedAt)
            .Select(review => new
            {
                review.Id,
                review.Rating,
                review.Comment,
                review.CreatedAt,
                CourseTitle = review.Course.Title,
                UserName = review.User.FirstName + " " + review.User.LastName,
                UserEmail = review.User.Email,
                Reports = _db.CourseReviewReports
                    .Where(report => report.ReviewId == review.Id)
                    .OrderByDescending(report => report.CreatedAt)
                    .Select(report => new
                    {
                        report.Reason,
                        report.CreatedAt,
                        ReporterName = report.Reporter.FirstName + " " + report.Reporter.LastName
                    })
                    .ToList()
            })
            .ToListAsync());
    }

    [HttpDelete("reviews/{id:guid}")]
    public async Task<IActionResult> DeleteReview(Guid id)
    {
        var review = await _db.CourseReviews.FindAsync(id);
        if (review is null)
            return NotFound();

        _db.CourseReviews.Remove(review);
        await _db.SaveChangesAsync();
        if (_audit is not null)
            await _audit.RecordAsync(GetUserId(), "review.deleted", "CourseReview", id.ToString());
        return NoContent();
    }

    [HttpGet("categories")]
    public async Task<IActionResult> GetCategories()
    {
        await EnsureCategoriesAsync();
        return Ok(await _db.CourseCategories
            .AsNoTracking()
            .OrderBy(category => category.Name)
            .ToListAsync());
    }

    [HttpPost("categories")]
    public async Task<IActionResult> CreateCategory([FromBody] CategoryDto dto)
    {
        var name = dto.Name?.Trim();
        if (string.IsNullOrWhiteSpace(name))
            return BadRequest(new { message = "Le nom de la catégorie est obligatoire." });

        await EnsureCategoriesAsync();
        if (await _db.CourseCategories.AnyAsync(category => category.Name == name))
            return Conflict(new { message = "Cette catégorie existe déjà." });

        var category = new CourseCategory { Name = name };
        _db.CourseCategories.Add(category);
        await _db.SaveChangesAsync();
        if (_audit is not null)
            await _audit.RecordAsync(GetUserId(), "category.created", "CourseCategory", category.Id.ToString(), category.Name);
        return Created($"api/admin/categories/{category.Id}", category);
    }

    [HttpPut("categories/{id:guid}/toggle")]
    public async Task<IActionResult> ToggleCategory(Guid id)
    {
        var category = await _db.CourseCategories.FindAsync(id);
        if (category is null)
            return NotFound();

        category.IsActive = !category.IsActive;
        await _db.SaveChangesAsync();
        if (_audit is not null)
            await _audit.RecordAsync(GetUserId(), "category.toggled", "CourseCategory", id.ToString(), category.IsActive.ToString());
        return Ok(category);
    }

    private Guid GetUserId() => Guid.Parse(User.FindFirst(
        System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

    private async Task EnsureCategoriesAsync()
    {
        var existing = await _db.CourseCategories
            .Select(category => category.Name)
            .ToListAsync();
        var courseCategories = await _db.Courses
            .Select(course => course.Category)
            .Where(category => category != "")
            .Distinct()
            .ToListAsync();

        foreach (var name in courseCategories.Except(existing, StringComparer.OrdinalIgnoreCase))
            _db.CourseCategories.Add(new CourseCategory { Name = name });

        if (courseCategories.Any(name => !existing.Contains(name)))
            await _db.SaveChangesAsync();
    }

    [HttpGet("reports/courses.csv")]
    public async Task<IActionResult> ExportCoursesReport()
    {
        var rows = await _db.Courses
            .Select(course => new
            {
                course.Title,
                course.Category,
                course.Level,
                course.IsPublished,
                course.IsArchived,
                Modules = course.Modules.Count,
                Enrollments = course.Enrollments.Count,
                Questions = _db.Questions.Count(question => question.CourseId == course.Id)
            })
            .OrderBy(row => row.Title)
            .ToListAsync();

        var csv = new StringBuilder();
        csv.AppendLine("Title,Category,Level,Published,Archived,Modules,Enrollments,Questions");
        foreach (var row in rows)
        {
            csv.AppendLine(string.Join(',',
                Csv(row.Title),
                Csv(row.Category),
                Csv(row.Level),
                row.IsPublished,
                row.IsArchived,
                row.Modules,
                row.Enrollments,
                row.Questions));
        }

        return File(Encoding.UTF8.GetBytes(csv.ToString()), "text/csv", "eduplatform-courses.csv");
    }

    private static string Csv(string value)
    {
        return $"\"{value.Replace("\"", "\"\"")}\"";
    }

    [HttpPut("users/{id:guid}/role")]
    public async Task<IActionResult> UpdateRole(Guid id, [FromBody] UpdateRoleDto dto)
    {
        if (!Enum.TryParse<UserRole>(dto.Role, true, out var role))
            return BadRequest(new { message = "Rôle invalide." });

        // An administrator who demotes themselves could leave the platform without any admin.
        if (id == GetUserId() && role != UserRole.Admin)
            return BadRequest(new { message = "Vous ne pouvez pas retirer votre propre rôle d'administrateur." });

        var user = await _db.Users.FindAsync(id);
        if (user == null)
            return NotFound();

        var previousRole = user.Role;
        user.Role = role;
        await _db.SaveChangesAsync();
        _accountCache?.Remove($"account-state:{id}");
        if (_audit is not null)
            await _audit.RecordAsync(GetUserId(), "user.role.changed", "User", id.ToString(), $"{previousRole} -> {role}");
        return Ok(new { user.Id, user.Role });
    }

    [HttpPut("users/{id:guid}/suspend")]
    public async Task<IActionResult> SuspendUser(Guid id)
    {
        // Suspending your own account would lock you out of the administration.
        if (id == GetUserId())
            return BadRequest(new { message = "Vous ne pouvez pas suspendre votre propre compte." });

        var user = await _db.Users.FindAsync(id);
        if (user == null)
            return NotFound();

        user.IsSuspended = true;
        await _db.SaveChangesAsync();
        _accountCache?.Remove($"account-state:{id}");
        if (_audit is not null)
            await _audit.RecordAsync(GetUserId(), "user.suspended", "User", id.ToString(), user.Email);
        return Ok(new { user.Id, user.IsSuspended });
    }

    [HttpPut("users/{id:guid}/reactivate")]
    public async Task<IActionResult> ReactivateUser(Guid id)
    {
        var user = await _db.Users.FindAsync(id);
        if (user == null)
            return NotFound();

        user.IsSuspended = false;
        await _db.SaveChangesAsync();
        _accountCache?.Remove($"account-state:{id}");
        if (_audit is not null)
            await _audit.RecordAsync(GetUserId(), "user.reactivated", "User", id.ToString(), user.Email);
        return Ok(new { user.Id, user.IsSuspended });
    }
}

public class UpdateRoleDto
{
    public string Role { get; set; } = string.Empty;
}

public class CategoryDto
{
    public string Name { get; set; } = string.Empty;
}