using EduPlatform.Core.Models;
using EduPlatform.Core.Services;
using EduPlatform.BigData.Kafka;
using EduPlatform.Data.Cache;
using EduPlatform.Data.Cassandra.Repositories;
using EduPlatform.Data.SqlServer;
using EduPlatform.API.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace EduPlatform.API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class CoursesController : ControllerBase
    {
        private readonly EduDbContext _db;
        private readonly CacheService _cache;
        private readonly IAssetStorage _assetStorage;
        private readonly IConfiguration _configuration;
        private readonly ActivityRepository _activityRepo;
        private readonly TestResultRepository _testRepo;
        private readonly EventProducer _eventProducer;
        private readonly AuditLogService? _audit;

        public CoursesController(
            EduDbContext db,
            CacheService cache,
            IAssetStorage assetStorage,
            IConfiguration configuration,
            ActivityRepository activityRepo,
            TestResultRepository testRepo,
            EventProducer eventProducer,
            AuditLogService? audit = null)
        {
            _db = db;
            _audit = audit;
            _cache = cache;
            _assetStorage = assetStorage;
            _configuration = configuration;
            _activityRepo = activityRepo;
            _testRepo = testRepo;
            _eventProducer = eventProducer;
        }

        [HttpGet]
        public async Task<IActionResult> GetAll(
            [FromQuery] string? category,
            [FromQuery] string? level)
        {
            var isUnfiltered = string.IsNullOrWhiteSpace(category) && string.IsNullOrWhiteSpace(level);
            List<CourseListItemDto>? courses = null;

            if (isUnfiltered)
                courses = await _cache.GetAsync<List<CourseListItemDto>>(CacheService.CourseListKey());

            if (courses is null)
            {
                var query = _db.Courses.Where(c => c.IsPublished && !c.IsArchived);

                if (!string.IsNullOrEmpty(category))
                {
                    var normalizedCategory = category.Trim().ToLowerInvariant();
                    query = query.Where(course => course.Category.ToLower() == normalizedCategory);
                }
                if (!string.IsNullOrEmpty(level))
                {
                    var normalizedLevel = level.Trim().ToLowerInvariant();
                    query = query.Where(course => course.Level.ToLower() == normalizedLevel);
                }

                courses = await query
                    .OrderByDescending(c => c.CreatedAt)
                    .Select(c => new CourseListItemDto
                    {
                        Id = c.Id,
                        Title = c.Title,
                        Description = c.Description,
                        Category = c.Category,
                        Level = c.Level,
                        DurationMinutes = c.DurationMinutes,
                        ThumbnailUrl = c.ThumbnailUrl,
                        Price = c.Price,
                        CreatedAt = c.CreatedAt,
                        ModuleCount = c.Modules.Count,
                        EnrollmentCount = c.Enrollments.Count
                    })
                    .ToListAsync();

                if (isUnfiltered)
                {
                    await _cache.SetAsync(CacheService.CourseListKey(), courses,
                        TimeSpan.FromMinutes(10));
                }
            }

            // Les notes sont volontairement calculees hors cache : un avis publie ou modere
            // doit se refleter immediatement, alors que la liste de cours tolere 10 minutes.
            await ApplyRatingsAsync(courses);
            return Ok(courses);
        }

        [HttpGet("paged")]
        public async Task<IActionResult> GetPaged(
            [FromQuery] string? category,
            [FromQuery] string? level,
            [FromQuery] string? search,
            [FromQuery] double? minRating,
            [FromQuery] string? sort = "recent",
            [FromQuery] int page = 1,
            [FromQuery] int pageSize = 12)
        {
            page = Math.Max(1, page);
            pageSize = Math.Clamp(pageSize, 1, 50);

            var query = _db.Courses
                .Where(course => course.IsPublished && !course.IsArchived)
                .Select(course => new CourseListItemDto
                {
                    Id = course.Id,
                    Title = course.Title,
                    Description = course.Description,
                    Category = course.Category,
                    Level = course.Level,
                    DurationMinutes = course.DurationMinutes,
                    ThumbnailUrl = course.ThumbnailUrl,
                    Price = course.Price,
                    CreatedAt = course.CreatedAt,
                    ModuleCount = course.Modules.Count,
                    EnrollmentCount = course.Enrollments.Count,
                    AverageRating = _db.CourseReviews
                        .Where(review => review.CourseId == course.Id)
                        .Select(review => (double?)review.Rating)
                        .Average() ?? 0,
                    ReviewCount = _db.CourseReviews.Count(review => review.CourseId == course.Id)
                });

            if (!string.IsNullOrWhiteSpace(category))
            {
                var normalizedCategory = category.Trim().ToLowerInvariant();
                query = query.Where(course => course.Category.ToLower() == normalizedCategory);
            }
            if (!string.IsNullOrWhiteSpace(level))
            {
                var normalizedLevel = level.Trim().ToLowerInvariant();
                query = query.Where(course => course.Level.ToLower() == normalizedLevel);
            }
            if (!string.IsNullOrWhiteSpace(search))
            {
                var term = search.Trim().ToLowerInvariant();
                query = query.Where(course =>
                    course.Title.ToLower().Contains(term)
                    || course.Description.ToLower().Contains(term)
                    || course.Category.ToLower().Contains(term));
            }
            if (minRating is > 0)
                query = query.Where(course => course.AverageRating >= minRating.Value);

            var totalItems = await query.CountAsync();
            var totalPages = Math.Max(1, (int)Math.Ceiling(totalItems / (double)pageSize));
            page = Math.Min(page, totalPages);
            var ordered = (sort ?? "recent").Trim().ToLowerInvariant() switch
            {
                "rating" => query
                    .OrderByDescending(course => course.ReviewCount > 0 ? course.AverageRating : -1)
                    .ThenByDescending(course => course.ReviewCount)
                    .ThenByDescending(course => course.CreatedAt),
                "popular" => query
                    .OrderByDescending(course => course.EnrollmentCount)
                    .ThenByDescending(course => course.CreatedAt),
                "title" => query.OrderBy(course => course.Title),
                "duration-asc" => query.OrderBy(course => course.DurationMinutes)
                    .ThenByDescending(course => course.CreatedAt),
                "duration-desc" => query.OrderByDescending(course => course.DurationMinutes)
                    .ThenByDescending(course => course.CreatedAt),
                _ => query.OrderByDescending(course => course.CreatedAt)
            };

            var skip = (int)Math.Min((long)(page - 1) * pageSize, int.MaxValue);
            var items = await ordered.Skip(skip).Take(pageSize).ToListAsync();

            return Ok(new PagedCourseResultDto
            {
                Items = items,
                TotalItems = totalItems,
                Page = page,
                PageSize = pageSize,
                TotalPages = totalPages
            });
        }

        [HttpGet("categories")]
        public async Task<IActionResult> GetPublicCategories()
        {
            var cached = await _cache.GetAsync<List<CourseCategoryDto>>(
                CacheService.CourseCategoriesKey());
            if (cached != null)
                return Ok(cached);

            var disabled = await _db.CourseCategories
                .Where(item => !item.IsActive)
                .Select(item => item.Name)
                .ToListAsync();

            // Seules les categories qui contiennent au moins un cours publie sont exposees :
            // une tuile de la page d'accueil doit toujours mener a des resultats.
            var categories = await _db.Courses
                .Where(c => c.IsPublished && !c.IsArchived && c.Category != "")
                .GroupBy(c => c.Category)
                .Select(group => new CourseCategoryDto
                {
                    Name = group.Key,
                    CourseCount = group.Count(),
                    ThumbnailUrl = group
                        .Where(c => c.ThumbnailUrl != "")
                        .OrderByDescending(c => c.CreatedAt)
                        .Select(c => c.ThumbnailUrl)
                        .FirstOrDefault() ?? string.Empty
                })
                .ToListAsync();

            categories = categories
                .Where(item => !disabled.Contains(item.Name, StringComparer.OrdinalIgnoreCase))
                .OrderByDescending(item => item.CourseCount)
                .ThenBy(item => item.Name)
                .ToList();

            await _cache.SetAsync(CacheService.CourseCategoriesKey(), categories,
                TimeSpan.FromMinutes(10));
            return Ok(categories);
        }

        [HttpGet("suggest")]
        public async Task<IActionResult> Suggest([FromQuery] string? term)
        {
            var normalizedTerm = term?.Trim().ToLowerInvariant() ?? string.Empty;
            var query = _db.Courses
                .AsNoTracking()
                .Where(course => course.IsPublished && !course.IsArchived);
            if (!string.IsNullOrWhiteSpace(normalizedTerm))
                query = query.Where(course => course.Title.ToLower().Contains(normalizedTerm));

            return Ok(await query
                .OrderByDescending(course => course.Enrollments.Count)
                .ThenBy(course => course.Title)
                .Take(8)
                .Select(course => new { course.Id, course.Title })
                .ToListAsync());
        }

        private async Task ApplyRatingsAsync(List<CourseListItemDto> courses)
        {
            if (courses.Count == 0)
                return;

            var ids = courses.Select(course => course.Id).ToList();
            var ratings = await _db.CourseReviews
                .Where(review => ids.Contains(review.CourseId))
                .GroupBy(review => review.CourseId)
                .Select(group => new
                {
                    CourseId = group.Key,
                    Average = group.Average(review => (double)review.Rating),
                    Count = group.Count()
                })
                .ToListAsync();

            var byCourse = ratings.ToDictionary(item => item.CourseId);
            foreach (var course in courses)
            {
                if (!byCourse.TryGetValue(course.Id, out var rating))
                {
                    course.AverageRating = 0;
                    course.ReviewCount = 0;
                    continue;
                }

                course.AverageRating = Math.Round(rating.Average, 1);
                course.ReviewCount = rating.Count;
            }
        }

        [HttpGet("stats")]
        public async Task<IActionResult> GetStats()
        {
            var cached = await _cache.GetAsync<CourseStatsDto>(CacheService.CourseStatsKey());
            if (cached != null)
                return Ok(cached);

            var publishedQuery = _db.Courses.Where(c => c.IsPublished && !c.IsArchived);

            var stats = new CourseStatsDto
            {
                PublishedCourses = await publishedQuery.CountAsync(),
                Categories = await publishedQuery.Select(c => c.Category).Distinct().CountAsync(),
                Modules = await _db.Modules
                    .CountAsync(m => publishedQuery.Select(c => c.Id).Contains(m.CourseId)),
                ActiveLearners = await _db.Enrollments.Select(e => e.UserId).Distinct().CountAsync()
            };

            await _cache.SetAsync(CacheService.CourseStatsKey(), stats, TimeSpan.FromMinutes(10));
            return Ok(stats);
        }

        private async Task AuditModerationAsync(string action, Guid courseId, string title, string details = "")
        {
            if (_audit is null)
                return;
            var actorId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            await _audit.RecordAsync(actorId, action, "Course", courseId.ToString(),
                string.IsNullOrEmpty(details) ? title : $"{title} - {details}");
        }

        [HttpGet("{id:guid}")]
        public async Task<IActionResult> GetById(Guid id)
        {
            var isPrivilegedViewer = false;
            var canViewContent = false;
            if (User.Identity?.IsAuthenticated == true)
            {
                var userId = Guid.Parse(User.FindFirst(
                    System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
                isPrivilegedViewer = User.IsInRole("Admin") ||
                    await _db.Courses.AnyAsync(c => c.Id == id && c.InstructorId == userId);
                canViewContent = isPrivilegedViewer || await _db.Enrollments.AnyAsync(e =>
                    e.UserId == userId && e.CourseId == id && e.PaymentStatus == "Completed");
            }

            Course? course = null;
            if (!isPrivilegedViewer)
                course = await _cache.GetAsync<Course>(CacheService.CourseKey(id));

            if (course == null)
            {
                var query = _db.Courses.Include(c => c.Modules).AsQueryable();
                if (!isPrivilegedViewer)
                    query = query.AsNoTracking();
                course = await query.FirstOrDefaultAsync(c => c.Id == id &&
                    ((!c.IsArchived && c.IsPublished) || isPrivilegedViewer));

                if (course == null) return NotFound();

                if (course.IsPublished)
                {
                    await _cache.SetAsync(CacheService.CourseKey(id), course,
                        TimeSpan.FromHours(1));
                }
            }

            // The course page lists the programme (titles, durations) to everyone, but the lesson
            // content itself is only for the author, admins and enrolled learners. The instance is
            // untracked (or deserialized from the cache), so clearing fields never reaches the database.
            if (!canViewContent && course.Modules is not null)
            {
                foreach (var module in course.Modules)
                {
                    module.Description = string.Empty;
                    module.VideoUrl = string.Empty;
                    module.SubtitlesUrl = string.Empty;
                }
            }

            return Ok(course);
        }

        [HttpGet("mine")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> GetMine()
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var query = _db.Courses.Include(c => c.Modules).AsQueryable();
            if (!User.IsInRole("Admin"))
                query = query.Where(c => c.InstructorId == userId);

            return Ok(await query.OrderByDescending(c => c.CreatedAt).ToListAsync());
        }

        [HttpGet("instructor-analytics")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> GetInstructorAnalytics()
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var courses = await _db.Courses
                .Where(c => User.IsInRole("Admin") || c.InstructorId == userId)
                .Select(c => new { c.Id, c.Title, c.IsPublished, c.Status })
                .ToListAsync();

            var courseIds = courses.Select(c => c.Id).ToList();
            var enrollments = await _db.Enrollments
                .Where(e => courseIds.Contains(e.CourseId))
                .GroupBy(e => e.CourseId)
                .Select(group => new { CourseId = group.Key, Count = group.Count() })
                .ToDictionaryAsync(item => item.CourseId, item => item.Count);

            var quizResults = new List<TestResult>();
            foreach (var course in courses)
                quizResults.AddRange(await _testRepo.GetResultsByCourseAsync(course.Id));

            return Ok(new
            {
                totalCourses = courses.Count,
                publishedCourses = courses.Count(c => c.IsPublished),
                pendingCourses = courses.Count(c => c.Status == CourseStatus.PendingReview),
                totalEnrollments = enrollments.Values.Sum(),
                totalQuizAttempts = quizResults.Count,
                averageQuizScore = quizResults.Count == 0
                    ? 0
                    : Math.Round(quizResults.Average(result => result.MaxScore == 0
                        ? 0
                        : (double)(result.Score / result.MaxScore * 100)), 1),
                passRate = quizResults.Count == 0
                    ? 0
                    : Math.Round(quizResults.Count(result => result.Passed) * 100d / quizResults.Count, 1),
                courses = courses.Select(course => new
                {
                    course.Title,
                    course.IsPublished,
                    status = course.Status.ToString(),
                    enrollments = enrollments.GetValueOrDefault(course.Id)
                })
            });
        }

        [HttpPost]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Create([FromBody] CreateCourseDto dto)
        {
            if (!IsValidCourse(dto))
                return BadRequest(new { message = "Le titre, la description, la catégorie et la durée sont obligatoires." });

            var instructorId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var course = new Course
            {
                Title = dto.Title,
                Description = dto.Description,
                Category = dto.Category,
                Level = dto.Level,
                DurationMinutes = dto.DurationMinutes,
                ThumbnailUrl = dto.ThumbnailUrl,
                Price = dto.Price,
                IsPublished = false,
                Status = CourseStatus.Draft,
                InstructorId = instructorId
            };
            _db.Courses.Add(course);
            await _db.SaveChangesAsync();

            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());
            return CreatedAtAction(nameof(GetById), new { id = course.Id }, course);
        }

        [HttpPost("{id:guid}/modules")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> CreateModule(Guid id, [FromBody] CreateModuleDto dto)
        {
            if (!IsValidModule(dto))
                return BadRequest(new { message = "Le titre, le contenu et la durée du module sont obligatoires." });

            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FirstOrDefaultAsync(c => c.Id == id);

            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            var module = new Module
            {
                CourseId = id,
                Title = dto.Title,
                // Le contenu du module est rendu en HTML brut cote Web : on ne stocke
                // que du balisage assaini, sans script ni attribut executable.
                Description = LessonHtml.Sanitize(dto.Description),
                VideoUrl = dto.VideoUrl,
                DurationMinutes = dto.DurationMinutes,
                Order = dto.Order
            };
            _db.Modules.Add(module);
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            return Ok(module);
        }

        [HttpPut("{id:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Update(Guid id, [FromBody] CreateCourseDto dto)
        {
            if (!IsValidCourse(dto))
                return BadRequest(new { message = "Le titre, la description, la catégorie et la durée sont obligatoires." });

            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(id);

            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            course.Title = dto.Title;
            course.Description = dto.Description;
            course.Category = dto.Category;
            course.Level = dto.Level;
            course.DurationMinutes = dto.DurationMinutes;
            course.ThumbnailUrl = dto.ThumbnailUrl;
            course.Price = dto.Price;
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            return Ok(course);
        }

        [HttpGet("pending")]
        [Authorize(Roles = "Admin")]
        public async Task<IActionResult> GetPendingReview()
        {
            var pending = await _db.Courses
                .Include(c => c.Modules)
                .Where(c => c.Status == CourseStatus.PendingReview)
                .OrderBy(c => c.CreatedAt)
                .Join(_db.Users, c => c.InstructorId, u => u.Id, (c, u) => new
                {
                    c.Id,
                    c.Title,
                    c.Description,
                    c.Category,
                    c.Level,
                    c.DurationMinutes,
                    ModuleCount = c.Modules.Count,
                    InstructorName = u.FirstName + " " + u.LastName,
                    InstructorEmail = u.Email
                })
                .ToListAsync();

            return Ok(pending);
        }

        [HttpPost("{id:guid}/submit-for-review")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> SubmitForReview(Guid id)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.Include(c => c.Modules)
                .FirstOrDefaultAsync(c => c.Id == id);

            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();
            if (!course.Modules.Any())
                return BadRequest(new { message = "Ajoutez au moins un module avant de soumettre le cours." });
            if (course.Status is not (CourseStatus.Draft or CourseStatus.Rejected))
                return BadRequest(new { message = "Ce cours a déjà été soumis ou approuvé." });

            course.Status = CourseStatus.PendingReview;
            course.RejectionReason = null;
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));

            return Ok(course);
        }

        [HttpPost("{id:guid}/approve")]
        [Authorize(Roles = "Admin")]
        public async Task<IActionResult> Approve(Guid id)
        {
            var course = await _db.Courses.FindAsync(id);
            if (course == null)
                return NotFound();
            if (course.Status != CourseStatus.PendingReview)
                return BadRequest(new { message = "Ce cours n'est pas en attente de validation." });

            course.Status = CourseStatus.Approved;
            course.IsPublished = true;
            course.RejectionReason = null;
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            await AuditModerationAsync("course.approved", id, course.Title);
            return Ok(course);
        }

        [HttpPost("{id:guid}/reject")]
        [Authorize(Roles = "Admin")]
        public async Task<IActionResult> Reject(Guid id, [FromBody] RejectCourseDto? dto)
        {
            var course = await _db.Courses.FindAsync(id);
            if (course == null)
                return NotFound();
            if (course.Status != CourseStatus.PendingReview)
                return BadRequest(new { message = "Ce cours n'est pas en attente de validation." });
            if (string.IsNullOrWhiteSpace(dto?.Reason))
                return BadRequest(new { message = "Le motif du rejet est obligatoire." });

            course.Status = CourseStatus.Rejected;
            course.IsPublished = false;
            course.RejectionReason = dto.Reason.Trim();
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));

            await AuditModerationAsync("course.rejected", id, course.Title, course.RejectionReason ?? string.Empty);
            return Ok(course);
        }

        [HttpPost("{id:guid}/publish")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Publish(Guid id)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.Include(c => c.Modules)
                .FirstOrDefaultAsync(c => c.Id == id);

            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();
            if (!course.Modules.Any())
                return BadRequest(new { message = "Ajoutez au moins un module avant de publier." });
            if (course.Status != CourseStatus.Approved && !User.IsInRole("Admin"))
                return BadRequest(new { message = "Ce cours doit d'abord être validé par un administrateur." });
            if (course.Status != CourseStatus.Approved)
                course.Status = CourseStatus.Approved;

            course.IsPublished = true;
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            await AuditModerationAsync("course.published", id, course.Title);
            return Ok(course);
        }

        [HttpPost("{id:guid}/unpublish")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Unpublish(Guid id)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(id);

            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            course.IsPublished = false;
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            await AuditModerationAsync("course.unpublished", id, course.Title);
            return Ok(course);
        }

        [HttpPost("{id:guid}/archive")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Archive(Guid id)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(id);

            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            course.IsPublished = false;
            course.IsArchived = true;
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            await AuditModerationAsync("course.archived", id, course.Title);
            return Ok(course);
        }

        [HttpPost("{id:guid}/restore")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> Restore(Guid id)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(id);

            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            course.IsArchived = false;
            course.IsPublished = false;
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            await AuditModerationAsync("course.restored", id, course.Title);
            return Ok(course);
        }

        [HttpDelete("{id:guid}")]
        [Authorize(Roles = "Admin")]
        public async Task<IActionResult> DeleteArchived(Guid id, [FromQuery] string confirm)
        {
            if (!string.Equals(confirm, "DELETE", StringComparison.Ordinal))
                return BadRequest(new { message = "Confirmation DELETE requise." });

            var course = await _db.Courses.FirstOrDefaultAsync(item =>
                item.Id == id && item.IsArchived);
            if (course == null)
                return NotFound(new { message = "Seuls les cours archivés peuvent être supprimés." });

            _db.Courses.Remove(course);
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            await AuditModerationAsync("course.deleted", id, course.Title);
            return NoContent();
        }

        [HttpDelete("{courseId:guid}/modules/{moduleId:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> DeleteModule(Guid courseId, Guid moduleId)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(courseId);
            var module = await _db.Modules.FirstOrDefaultAsync(m =>
                m.Id == moduleId && m.CourseId == courseId);

            if (course == null || module == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            _db.Modules.Remove(module);
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(courseId));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            return NoContent();
        }

        [HttpPut("{courseId:guid}/modules/{moduleId:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> UpdateModule(
            Guid courseId,
            Guid moduleId,
            [FromBody] CreateModuleDto dto)
        {
            if (!IsValidModule(dto))
                return BadRequest(new { message = "Le titre, le contenu et la durée du module sont obligatoires." });

            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(courseId);
            var module = await _db.Modules.FirstOrDefaultAsync(m =>
                m.Id == moduleId && m.CourseId == courseId);

            if (course == null || module == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            module.Title = dto.Title;
            module.Description = LessonHtml.Sanitize(dto.Description);
            module.VideoUrl = dto.VideoUrl;
            module.DurationMinutes = dto.DurationMinutes;
            module.Order = dto.Order;
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(courseId));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            return Ok(module);
        }

        [HttpPost("{courseId:guid}/modules/{moduleId:guid}/video")]
        [Authorize(Roles = "Instructor,Admin")]
        [RequestSizeLimit(100_000_000)]
        public async Task<IActionResult> UploadModuleVideo(
            Guid courseId,
            Guid moduleId,
            IFormFile video)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(courseId);
            var module = await _db.Modules.FirstOrDefaultAsync(m =>
                m.Id == moduleId && m.CourseId == courseId);

            if (course == null || module == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();
            if (video is null)
                return BadRequest(new { message = "Sélectionnez une vidéo." });
            var validationError = CourseMediaValidator.ValidateVideo(
                video.FileName, video.ContentType, video.Length);
            if (validationError is not null)
                return BadRequest(new { message = validationError });

            var extension = Path.GetExtension(video.FileName).ToLowerInvariant();

            var fileName = $"{moduleId}{extension}";
            var assetKey = $"uploads/courses/{courseId}/{fileName}";
            await using var videoStream = video.OpenReadStream();
            await _assetStorage.SaveAsync(assetKey, videoStream, HttpContext.RequestAborted);

            var publicBaseUrl = _configuration["PublicBaseUrl"]
                ?? $"{Request.Scheme}://{Request.Host}";
            module.VideoUrl = _assetStorage.GetPublicUrl(assetKey, publicBaseUrl);
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(courseId));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            return Ok(module);
        }

        [HttpPost("{courseId:guid}/modules/{moduleId:guid}/subtitles")]
        [Authorize(Roles = "Instructor,Admin")]
        [RequestSizeLimit(1_000_000)]
        public async Task<IActionResult> UploadModuleSubtitles(
            Guid courseId,
            Guid moduleId,
            IFormFile subtitles)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(courseId);
            var module = await _db.Modules.FirstOrDefaultAsync(item =>
                item.Id == moduleId && item.CourseId == courseId);
            if (course is null || module is null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();
            if (subtitles is null || subtitles.Length == 0)
                return BadRequest(new { message = "Sélectionnez un fichier VTT." });
            if (!string.Equals(Path.GetExtension(subtitles.FileName), ".vtt", StringComparison.OrdinalIgnoreCase))
                return BadRequest(new { message = "Le fichier de sous-titres doit être au format VTT." });

            using var reader = new StreamReader(subtitles.OpenReadStream());
            var content = await reader.ReadToEndAsync();
            if (!content.TrimStart().StartsWith("WEBVTT", StringComparison.OrdinalIgnoreCase))
                return BadRequest(new { message = "Le fichier ne contient pas un en-tête WEBVTT valide." });

            var fileName = $"{moduleId:N}.vtt";
            var assetKey = $"uploads/courses/{courseId}/subtitles/{fileName}";
            await using var subtitleStream = new MemoryStream(System.Text.Encoding.UTF8.GetBytes(content));
            await _assetStorage.SaveAsync(assetKey, subtitleStream, HttpContext.RequestAborted);
            var publicBaseUrl = _configuration["PublicBaseUrl"] ?? $"{Request.Scheme}://{Request.Host}";
            module.SubtitlesUrl = $"{_assetStorage.GetPublicUrl(assetKey, publicBaseUrl)}?v={DateTime.UtcNow.Ticks}";
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(courseId));
            return Ok(module);
        }

        [HttpGet("{courseId:guid}/resources")]
        [Authorize]
        public async Task<IActionResult> GetResources(Guid courseId)
        {
            var course = await _db.Courses.AsNoTracking().FirstOrDefaultAsync(item =>
                item.Id == courseId && !item.IsArchived);
            if (course is null)
                return NotFound();

            // A draft or pending course is only visible to its author and to admins; this lets the
            // instructor open the management page of a course that is not published yet.
            if (!course.IsPublished)
            {
                var callerId = Guid.Parse(User.FindFirst(
                    System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
                var isAuthor = User.IsInRole("Instructor") && course.InstructorId == callerId;
                if (!isAuthor && !User.IsInRole("Admin"))
                    return NotFound();
            }

            if (!await CanAccessCourseAsync(courseId))
                return Forbid();

            return Ok(await _db.CourseResources
                .AsNoTracking()
                .Where(resource => resource.CourseId == courseId)
                .OrderBy(resource => resource.FileName)
                .Select(resource => new
                {
                    resource.Id,
                    resource.FileName,
                    resource.ContentType,
                    resource.SizeBytes,
                    resource.CreatedAt
                })
                .ToListAsync());
        }

        [HttpPost("{courseId:guid}/resources")]
        [Authorize(Roles = "Instructor,Admin")]
        [RequestSizeLimit(25_000_000)]
        public async Task<IActionResult> UploadResource(Guid courseId, IFormFile resource)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(courseId);
            if (course is null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();
            if (resource is null || resource.Length == 0)
                return BadRequest(new { message = "Sélectionnez une ressource." });

            var extension = Path.GetExtension(resource.FileName).ToLowerInvariant();
            var allowedExtensions = new[]
            {
                ".pdf", ".zip", ".txt", ".md", ".doc", ".docx", ".ppt", ".pptx",
                ".csv", ".py", ".js", ".cs", ".html"
            };
            if (!allowedExtensions.Contains(extension))
                return BadRequest(new { message = "Formats acceptés : PDF, ZIP, documents, présentations, texte ou code." });

            var storedFileName = $"{Guid.NewGuid():N}{extension}";
            var assetKey = $"uploads/courses/{courseId}/resources/{storedFileName}";
            await using var resourceStream = resource.OpenReadStream();
            await _assetStorage.SaveAsync(assetKey, resourceStream, HttpContext.RequestAborted);

            var entity = new CourseResource
            {
                CourseId = courseId,
                FileName = Path.GetFileName(resource.FileName),
                StoredFileName = storedFileName,
                ContentType = string.IsNullOrWhiteSpace(resource.ContentType)
                    ? "application/octet-stream"
                    : resource.ContentType,
                SizeBytes = resource.Length
            };
            _db.CourseResources.Add(entity);
            await _db.SaveChangesAsync();
            return Ok(new { entity.Id, entity.FileName, entity.ContentType, entity.SizeBytes, entity.CreatedAt });
        }

        [HttpGet("{courseId:guid}/resources/{resourceId:guid}/download")]
        [Authorize]
        public async Task<IActionResult> DownloadResource(Guid courseId, Guid resourceId)
        {
            if (!await CanAccessCourseAsync(courseId))
                return Forbid();

            var resource = await _db.CourseResources.AsNoTracking().FirstOrDefaultAsync(item =>
                item.Id == resourceId && item.CourseId == courseId);
            if (resource is null)
                return NotFound();

            var assetKey = $"uploads/courses/{courseId}/resources/{resource.StoredFileName}";
            var stream = await _assetStorage.OpenReadAsync(assetKey, HttpContext.RequestAborted);
            if (stream is null)
                return NotFound();

            return File(stream, resource.ContentType, resource.FileName, enableRangeProcessing: true);
        }

        [HttpDelete("{courseId:guid}/resources/{resourceId:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> DeleteResource(Guid courseId, Guid resourceId)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(courseId);
            if (course is null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            var resource = await _db.CourseResources.FirstOrDefaultAsync(item =>
                item.Id == resourceId && item.CourseId == courseId);
            if (resource is null)
                return NotFound();

            var assetKey = $"uploads/courses/{courseId}/resources/{resource.StoredFileName}";
            await _assetStorage.DeleteAsync(assetKey, HttpContext.RequestAborted);
            _db.CourseResources.Remove(resource);
            await _db.SaveChangesAsync();
            return NoContent();
        }

        private async Task<bool> CanAccessCourseAsync(Guid courseId)
        {
            if (User.IsInRole("Admin"))
                return true;
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            if (User.IsInRole("Instructor") && await _db.Courses.AnyAsync(course =>
                course.Id == courseId && course.InstructorId == userId))
                return true;
            return await _db.Enrollments.AnyAsync(enrollment =>
                enrollment.CourseId == courseId && enrollment.UserId == userId
                && enrollment.PaymentStatus == "Completed");
        }

        [HttpPost("{id:guid}/thumbnail")]
        [Authorize(Roles = "Instructor,Admin")]
        [RequestSizeLimit(10_000_000)]
        public async Task<IActionResult> UploadThumbnail(Guid id, IFormFile thumbnail)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(id);
            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();
            if (thumbnail == null || thumbnail.Length == 0)
                return BadRequest(new { message = "Sélectionnez une image." });

            var allowedExtensions = new[] { ".jpg", ".jpeg", ".png", ".webp" };
            var extension = Path.GetExtension(thumbnail.FileName).ToLowerInvariant();
            if (!allowedExtensions.Contains(extension))
                return BadRequest(new { message = "Formats acceptés : jpg, png, webp." });

            var fileName = $"thumbnail{extension}";
            var assetKey = $"uploads/courses/{id}/{fileName}";
            await using var thumbnailStream = thumbnail.OpenReadStream();
            await _assetStorage.SaveAsync(assetKey, thumbnailStream, HttpContext.RequestAborted);

            var publicBaseUrl = _configuration["PublicBaseUrl"]
                ?? $"{Request.Scheme}://{Request.Host}";
            course.ThumbnailUrl = $"{_assetStorage.GetPublicUrl(assetKey, publicBaseUrl)}?v={DateTime.UtcNow.Ticks}";
            await _db.SaveChangesAsync();
            await _cache.RemoveAsync(CacheService.CourseKey(id));
            await _cache.RemoveAsync(CacheService.CourseListKey());
            await _cache.RemoveAsync(CacheService.CourseCategoriesKey());
            await _cache.RemoveAsync(CacheService.CourseStatsKey());

            return Ok(course);
        }

        private static bool IsValidCourse(CreateCourseDto dto)
        {
            return !string.IsNullOrWhiteSpace(dto.Title)
                && !string.IsNullOrWhiteSpace(dto.Description)
                && !string.IsNullOrWhiteSpace(dto.Category)
                && dto.DurationMinutes > 0
                && dto.Price >= 0;
        }

        private static bool IsValidModule(CreateModuleDto dto)
        {
            return !string.IsNullOrWhiteSpace(dto.Title)
                && !string.IsNullOrWhiteSpace(dto.Description)
                && dto.DurationMinutes > 0
                && dto.Order > 0;
        }

        [HttpGet("{id:guid}/prerequisites")]
        [AllowAnonymous]
        public async Task<IActionResult> GetPrerequisites(Guid id)
        {
            return Ok(await _db.CoursePrerequisites
                .AsNoTracking()
                .Where(item => item.CourseId == id)
                .Select(item => new { item.PrerequisiteCourseId, title = item.PrerequisiteCourse.Title })
                .ToListAsync());
        }

        [HttpPost("{id:guid}/prerequisites/{prerequisiteId:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> AddPrerequisite(Guid id, Guid prerequisiteId)
        {
            if (id == prerequisiteId)
                return BadRequest(new { message = "Un cours ne peut pas être son propre prérequis." });

            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(id);
            var prerequisite = await _db.Courses.FindAsync(prerequisiteId);
            if (course is null || prerequisite is null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            var createsCycle = await HasPrerequisitePathAsync(prerequisiteId, id, new HashSet<Guid>());
            if (createsCycle)
                return Conflict(new { message = "Ce prérequis créerait une dépendance circulaire." });
            if (!await _db.CoursePrerequisites.AnyAsync(item =>
                item.CourseId == id && item.PrerequisiteCourseId == prerequisiteId))
            {
                _db.CoursePrerequisites.Add(new CoursePrerequisite
                {
                    CourseId = id,
                    PrerequisiteCourseId = prerequisiteId
                });
                await _db.SaveChangesAsync();
            }

            return Ok(new { prerequisiteCourseId = prerequisiteId, title = prerequisite.Title });
        }

        [HttpDelete("{id:guid}/prerequisites/{prerequisiteId:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> RemovePrerequisite(Guid id, Guid prerequisiteId)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(id);
            if (course is null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            var prerequisite = await _db.CoursePrerequisites.FindAsync(id, prerequisiteId);
            if (prerequisite is null)
                return NotFound();
            _db.CoursePrerequisites.Remove(prerequisite);
            await _db.SaveChangesAsync();
            return NoContent();
        }

        [HttpPost("{id:guid}/enroll")]
        [Authorize]
        public async Task<IActionResult> Enroll(Guid id)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var course = await _db.Courses.FirstOrDefaultAsync(c =>
                c.Id == id && c.IsPublished);
            if (course == null)
                return NotFound(new { message = "Cours introuvable ou non publié." });
            if (course.Price > 0)
                return BadRequest(new { message = "Utilisez le parcours d'inscription avec sélection de plan." });

            var prerequisiteIds = await _db.CoursePrerequisites
                .Where(item => item.CourseId == id)
                .Select(item => item.PrerequisiteCourseId)
                .ToListAsync();
            foreach (var prerequisiteId in prerequisiteIds)
            {
                var moduleIds = await _db.Modules
                    .Where(module => module.CourseId == prerequisiteId)
                    .Select(module => module.Id)
                    .ToListAsync();
                var completedModules = await _db.ModuleProgresses.CountAsync(progress =>
                    progress.UserId == userId && progress.CourseId == prerequisiteId && progress.IsCompleted);
                if (moduleIds.Count == 0 || completedModules < moduleIds.Count)
                {
                    var title = await _db.Courses.Where(item => item.Id == prerequisiteId)
                        .Select(item => item.Title).FirstAsync();
                    return Conflict(new { message = $"Terminez d'abord le cours prérequis : {title}." });
                }
            }

            if (_db.Enrollments.Any(e => e.UserId == userId && e.CourseId == id))
                return BadRequest(new { message = "Déjà inscrit à ce cours" });

            var enrollment = new Enrollment
            {
                UserId = userId,
                CourseId = id,
                EnrolledAt = DateTime.UtcNow
            };
            _db.Enrollments.Add(enrollment);
            await _db.SaveChangesAsync();

            await PublishActivityBestEffortAsync(new UserActivityEvent
            {
                UserId = userId,
                CourseId = id,
                ActionType = "course_enrolled",
                PageUrl = $"/courses/{id}",
                DeviceType = "web"
            });

            return Ok(new { message = "Inscription réussie" });
        }

        private async Task<bool> HasPrerequisitePathAsync(Guid currentId, Guid targetId, HashSet<Guid> visited)
        {
            if (!visited.Add(currentId))
                return false;
            var nextIds = await _db.CoursePrerequisites
                .Where(item => item.CourseId == currentId)
                .Select(item => item.PrerequisiteCourseId)
                .ToListAsync();
            if (nextIds.Contains(targetId))
                return true;
            foreach (var nextId in nextIds)
            {
                if (await HasPrerequisitePathAsync(nextId, targetId, visited))
                    return true;
            }
            return false;
        }

        private async Task PublishActivityBestEffortAsync(UserActivityEvent activity)
        {
            try
            {
                await _activityRepo.LogActivityAsync(activity);
            }
            catch
            {
            }

            try
            {
                await _eventProducer.PublishActivityAsync(activity);
            }
            catch
            {
            }
        }

        [HttpGet("{id:guid}/enrollment-status")]
        [Authorize]
        public async Task<IActionResult> GetEnrollmentStatus(Guid id)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var isEnrolled = await _db.Enrollments
                .AsNoTracking()
                .AnyAsync(e => e.UserId == userId && e.CourseId == id
                    && e.PaymentStatus == "Completed");
            return Ok(isEnrolled);
        }

        [HttpGet("{id:guid}/students")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> GetStudents(Guid id)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var course = await _db.Courses.FindAsync(id);
            if (course == null)
                return NotFound();
            if (!User.IsInRole("Admin") && course.InstructorId != userId)
                return Forbid();

            var enrollments = await _db.Enrollments
                .Where(e => e.CourseId == id && e.PaymentStatus == "Completed")
                .Include(e => e.User)
                .OrderByDescending(e => e.EnrolledAt)
                .ToListAsync();

            // Same rule as the learner dashboard: completed modules / modules. Time spent is only a
            // fallback for a course that has no module yet.
            var totalModules = await _db.Modules.CountAsync(module => module.CourseId == id);
            var completedByUser = totalModules == 0
                ? new Dictionary<Guid, int>()
                : await _db.ModuleProgresses
                    .Where(progress => progress.CourseId == id && progress.IsCompleted)
                    .GroupBy(progress => progress.UserId)
                    .Select(group => new { UserId = group.Key, Count = group.Count() })
                    .ToDictionaryAsync(item => item.UserId, item => item.Count);
            var expectedTimeSeconds = Math.Max(course.DurationMinutes * 60, 1);
            var students = new List<object>();
            foreach (var enrollment in enrollments)
            {
                int progressPercent;
                if (totalModules > 0)
                {
                    var completed = completedByUser.GetValueOrDefault(enrollment.UserId);
                    progressPercent = Math.Clamp((int)Math.Round(completed * 100d / totalModules), 0, 100);
                }
                else
                {
                    var totalTimeSeconds = await _activityRepo
                        .GetTotalTimeOnCourseAsync(enrollment.UserId, id);
                    progressPercent = Math.Clamp(
                        (int)Math.Round(totalTimeSeconds * 100d / expectedTimeSeconds), 0, 100);
                }

                students.Add(new
                {
                    UserId = enrollment.UserId,
                    FirstName = enrollment.User.FirstName,
                    LastName = enrollment.User.LastName,
                    Email = enrollment.User.Email,
                    enrollment.EnrolledAt,
                    ProgressPercent = progressPercent
                });
            }

            return Ok(students);
        }
    }

    public class CreateCourseDto
    {
        public string Title { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public string Category { get; set; } = string.Empty;
        public string Level { get; set; } = "Debutant";
        public int DurationMinutes { get; set; }
        public string ThumbnailUrl { get; set; } = string.Empty;
        public decimal Price { get; set; }
    }

    public class RejectCourseDto
    {
        public string? Reason { get; set; }
    }

    public class CreateModuleDto
    {
        public string Title { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public string VideoUrl { get; set; } = string.Empty;
        public int DurationMinutes { get; set; }
        public int Order { get; set; }
    }

    /// <summary>
    /// Projection du catalogue public. Volontairement distincte de l'entite <see cref="Course"/> :
    /// elle expose la vignette et les agregats d'affichage sans transporter les modules complets.
    /// </summary>
    public class CourseListItemDto
    {
        public Guid Id { get; set; }
        public string Title { get; set; } = string.Empty;
        public string Description { get; set; } = string.Empty;
        public string Category { get; set; } = string.Empty;
        public string Level { get; set; } = string.Empty;
        public int DurationMinutes { get; set; }
        public string ThumbnailUrl { get; set; } = string.Empty;
        public decimal Price { get; set; }
        public DateTime CreatedAt { get; set; }
        public int ModuleCount { get; set; }
        public int EnrollmentCount { get; set; }
        public double AverageRating { get; set; }
        public int ReviewCount { get; set; }
    }

    public class PagedCourseResultDto
    {
        public List<CourseListItemDto> Items { get; set; } = new();
        public int TotalItems { get; set; }
        public int Page { get; set; }
        public int PageSize { get; set; }
        public int TotalPages { get; set; }
    }

    public class CourseCategoryDto
    {
        public string Name { get; set; } = string.Empty;
        public int CourseCount { get; set; }
        public string ThumbnailUrl { get; set; } = string.Empty;
    }

    public class CourseStatsDto
    {
        public int PublishedCourses { get; set; }
        public int Categories { get; set; }
        public int Modules { get; set; }
        public int ActiveLearners { get; set; }
    }
}