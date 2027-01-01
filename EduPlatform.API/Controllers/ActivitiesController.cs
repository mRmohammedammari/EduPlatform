using EduPlatform.Core.Activities;
using EduPlatform.Core.Models;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace EduPlatform.API.Controllers
{
    /// <summary>
    /// Activites ludiques autonomes (quiz, roue, anagramme, ...) creees par les enseignants
    /// a partir de modeles. Tout utilisateur connecte peut jouer les activites publiques.
    /// </summary>
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class ActivitiesController : ControllerBase
    {
        private readonly EduDbContext _db;

        public ActivitiesController(EduDbContext db)
        {
            _db = db;
        }

        private Guid CurrentUserId => Guid.Parse(User.FindFirst(
            System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

        private bool CanManage(LearningActivity activity) =>
            User.IsInRole("Admin") || activity.OwnerId == CurrentUserId;

        [HttpGet]
        public async Task<IActionResult> List([FromQuery] string? template, [FromQuery] bool mine = false)
        {
            var userId = CurrentUserId;
            var query = _db.LearningActivities.AsNoTracking()
                .Where(a => a.IsPublic || a.OwnerId == userId);
            if (mine)
                query = query.Where(a => a.OwnerId == userId);
            if (!string.IsNullOrWhiteSpace(template))
                query = query.Where(a => a.Template == template);

            var items = await query
                .OrderByDescending(a => a.UpdatedAt)
                .Take(200)
                .Join(_db.Users, a => a.OwnerId, u => u.Id, (a, u) => new
                {
                    a.Id,
                    a.Title,
                    a.Template,
                    a.IsPublic,
                    a.UpdatedAt,
                    OwnerName = u.FirstName + " " + u.LastName,
                    Mine = a.OwnerId == userId
                })
                .ToListAsync();
            return Ok(items);
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> Get(Guid id)
        {
            var activity = await _db.LearningActivities.AsNoTracking().FirstOrDefaultAsync(a => a.Id == id);
            if (activity == null || (!activity.IsPublic && !CanManage(activity)))
                return NotFound();

            return Ok(new
            {
                activity.Id,
                activity.Title,
                activity.Template,
                activity.Content,
                activity.IsPublic,
                activity.UpdatedAt,
                CanEdit = CanManage(activity)
            });
        }

        [HttpPost]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Create([FromBody] ActivityDto dto)
        {
            var activity = new LearningActivity { OwnerId = CurrentUserId };
            var error = Apply(activity, dto);
            if (error != null)
                return BadRequest(new { message = error });

            _db.LearningActivities.Add(activity);
            await _db.SaveChangesAsync();
            return CreatedAtAction(nameof(Get), new { id = activity.Id }, new { activity.Id, activity.Title, activity.Template });
        }

        [HttpPut("{id:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Update(Guid id, [FromBody] ActivityDto dto)
        {
            var activity = await _db.LearningActivities.FirstOrDefaultAsync(a => a.Id == id);
            if (activity == null)
                return NotFound();
            if (!CanManage(activity))
                return Forbid();

            var error = Apply(activity, dto);
            if (error != null)
                return BadRequest(new { message = error });

            await _db.SaveChangesAsync();
            return Ok(new { activity.Id, activity.Title, activity.Template });
        }

        [HttpDelete("{id:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Delete(Guid id)
        {
            var activity = await _db.LearningActivities.FirstOrDefaultAsync(a => a.Id == id);
            if (activity == null)
                return NotFound();
            if (!CanManage(activity))
                return Forbid();

            _db.LearningActivities.Remove(activity);
            await _db.SaveChangesAsync();
            return NoContent();
        }

        private static string? Apply(LearningActivity activity, ActivityDto dto)
        {
            var title = (dto.Title ?? string.Empty).Trim();
            if (title.Length == 0)
                return "Le titre de l'activité est obligatoire.";
            if (title.Length > 200)
                return "Le titre est trop long (200 caractères maximum).";

            // Le modele d'une activite existante ne change pas : le contenu n'aurait plus le bon format.
            var template = string.IsNullOrEmpty(activity.Template) ? dto.Template : activity.Template;
            var validation = ActivityContentValidator.Validate(template, dto.Content);
            if (!validation.Ok)
                return validation.Error;

            activity.Title = title;
            activity.Template = template!;
            activity.Content = validation.Content;
            activity.IsPublic = dto.IsPublic;
            activity.UpdatedAt = DateTime.UtcNow;
            return null;
        }
    }

    public class ActivityDto
    {
        public string? Title { get; set; }
        public string? Template { get; set; }
        /// <summary>JSON du contenu (format selon le modele).</summary>
        public string? Content { get; set; }
        public bool IsPublic { get; set; } = true;
    }
}
