using EduPlatform.Core.Models;
using EduPlatform.Core.Services;
using EduPlatform.BigData.Kafka;
using EduPlatform.Data.Cassandra.Repositories;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using EduPlatform.API.Services;
using EduPlatform.API.Hubs;

namespace EduPlatform.API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class ProgressController : ControllerBase
    {
        private readonly ActivityRepository _activityRepo;
        private readonly EventProducer _eventProducer;
        private readonly EduDbContext _db;
        private readonly IPaymentGateway _paymentGateway;
        private readonly IHubContext<NotificationsHub> _notificationsHub;
        private readonly NotificationDispatcher _notificationDispatcher;
        private readonly bool _allowDemoPayments;

        public ProgressController(
            ActivityRepository activityRepo,
            EventProducer eventProducer,
            EduDbContext db,
            IPaymentGateway paymentGateway,
            IHubContext<NotificationsHub> notificationsHub,
            NotificationDispatcher notificationDispatcher,
            IConfiguration? configuration = null)
        {
            _activityRepo = activityRepo;
            _eventProducer = eventProducer;
            _db = db;
            _paymentGateway = paymentGateway;
            _notificationsHub = notificationsHub;
            _notificationDispatcher = notificationDispatcher;
            // The demo gateway "validates" any payment id. Production sets Payments:AllowDemo=false.
            _allowDemoPayments = configuration?.GetValue("Payments:AllowDemo", true) ?? true;
        }

        private bool DemoPaymentsBlocked => _paymentGateway is DemoPaymentGateway && !_allowDemoPayments;

        [HttpGet("enrollments")]
        public async Task<IActionResult> GetEnrollments()
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var enrollments = await _db.Enrollments
                .AsNoTracking()
                .Where(e => e.UserId == userId && e.PaymentStatus == "Completed")
                .Include(e => e.Course)
                .ToListAsync();

            var progress = new List<object>();
            foreach (var enrollment in enrollments)
            {
                var progressPercent = await CalculateProgressPercentAsync(
                    userId, enrollment.CourseId, enrollment.Course.DurationMinutes);

                progress.Add(new
                {
                    enrollment.CourseId,
                    CourseTitle = enrollment.Course.Title,
                    enrollment.EnrolledAt,
                    ProgressPercent = progressPercent
                });
            }

            return Ok(progress);
        }

        [HttpGet("dashboard")]
        public async Task<IActionResult> GetDashboard()
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var courseIds = await _db.Enrollments
                .Where(enrollment => enrollment.UserId == userId && enrollment.PaymentStatus == "Completed")
                .Select(enrollment => enrollment.CourseId)
                .ToListAsync();
            var activities = await _activityRepo.GetUserActivitiesAsync(userId, courseIds, 100);
            var today = DateTime.UtcNow.Date;
            var activeDates = activities
                .Select(activity => activity.EventTime.ToUniversalTime().Date)
                .Distinct()
                .ToHashSet();
            var streak = 0;
            for (var date = today; activeDates.Contains(date); date = date.AddDays(-1))
                streak++;

            var weekStart = today.AddDays(-6);
            var weekMinutes = activities
                .Where(activity => activity.EventTime.ToUniversalTime().Date >= weekStart)
                .Sum(activity => activity.DurationSec) / 60;
            const int weeklyGoalMinutes = 300;
            // Un cours est termine quand TOUS ses modules sont termines (et qu'il en a au moins un).
            var completedCourses = await _db.Enrollments
                .Where(enrollment => enrollment.UserId == userId && enrollment.PaymentStatus == "Completed")
                .Select(enrollment => enrollment.CourseId)
                .Where(courseId => _db.Modules.Any(module => module.CourseId == courseId)
                    && !_db.Modules.Any(module => module.CourseId == courseId
                        && !_db.ModuleProgresses.Any(progress => progress.UserId == userId
                            && progress.ModuleId == module.Id && progress.IsCompleted)))
                .Distinct()
                .CountAsync();
            var xp = (completedCourses * 100) + (activities.Sum(activity => activity.DurationSec) / 60) + (activeDates.Count * 10);
            var level = Math.Max(1, xp / 250 + 1);
            var nextLevelXp = level * 250;

            return Ok(new
            {
                weeklyMinutes = weekMinutes,
                weeklyGoalMinutes,
                weeklyGoalPercent = Math.Min(100, weekMinutes * 100 / weeklyGoalMinutes),
                activeDayStreak = streak,
                activeDaysThisWeek = activeDates.Count(date => date >= weekStart && date <= today),
                xp,
                level,
                nextLevelXp,
                badges = new[]
                {
                    new { code = "first-course", label = "Premier cours", earned = courseIds.Count > 0 },
                    new { code = "course-complete", label = "Cours terminé", earned = completedCourses > 0 },
                    new { code = "week-streak", label = "Série de 7 jours", earned = streak >= 7 },
                    new { code = "time-invested", label = "10 heures d'apprentissage", earned = activities.Sum(activity => activity.DurationSec) >= 36_000 }
                }
            });
        }

        /// <summary>
        /// Avancement de l'apprenant sur chaque module d'un cours :
        /// alimente les pastilles « termine » et la reprise de lecture video.
        /// </summary>
        [HttpGet("course/{courseId:guid}/modules")]
        public async Task<IActionResult> GetModuleProgress(Guid courseId)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var progress = await _db.ModuleProgresses
                .Where(item => item.UserId == userId && item.CourseId == courseId)
                .Select(item => new
                {
                    item.ModuleId,
                    item.LastPositionSeconds,
                    item.WatchedRatio,
                    item.IsCompleted,
                    item.CompletedAt
                })
                .ToListAsync();

            return Ok(progress);
        }

        /// <summary>
        /// Enregistre la position de lecture et la fraction visionnee d'un module.
        /// </summary>
        /// <remarks>
        /// La completion est irreversible : <c>WatchedRatio</c> ne redescend jamais et
        /// <c>IsCompleted</c> ne repasse pas a faux. Un apprenant qui revient au debut
        /// d'une video ne doit pas perdre un module deja valide.
        /// </remarks>
        [HttpPost("module")]
        public async Task<IActionResult> SaveModuleProgress([FromBody] ModuleProgressDto dto)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var module = await _db.Modules
                .Where(item => item.Id == dto.ModuleId)
                .Select(item => new { item.Id, item.CourseId })
                .FirstOrDefaultAsync();

            if (module is null)
                return NotFound(new { message = "Module introuvable." });

            var enrolled = await _db.Enrollments.AnyAsync(enrollment =>
                enrollment.UserId == userId && enrollment.CourseId == module.CourseId
                && enrollment.PaymentStatus == "Completed");
            if (!enrolled)
                return Forbid();

            var ratio = Math.Clamp(dto.WatchedRatio, 0d, 1d);
            var position = Math.Max(0, dto.PositionSeconds);

            var progress = await _db.ModuleProgresses.FirstOrDefaultAsync(item =>
                item.UserId == userId && item.ModuleId == dto.ModuleId);

            if (progress is null)
            {
                progress = new ModuleProgress
                {
                    UserId = userId,
                    ModuleId = dto.ModuleId,
                    CourseId = module.CourseId
                };
                _db.ModuleProgresses.Add(progress);
            }

            progress.LastPositionSeconds = position;
            progress.WatchedRatio = Math.Max(progress.WatchedRatio, ratio);
            progress.UpdatedAt = DateTime.UtcNow;

            // 90 % : les generiques de fin ne doivent pas empecher la validation.
            var reachedCompletion = dto.MarkCompleted || progress.WatchedRatio >= 0.9d;
            if (reachedCompletion && !progress.IsCompleted)
            {
                progress.IsCompleted = true;
                progress.CompletedAt = DateTime.UtcNow;
            }

            await _db.SaveChangesAsync();

            var totalModules = await _db.Modules.CountAsync(item => item.CourseId == module.CourseId);
            var completedModules = await _db.ModuleProgresses.CountAsync(item =>
                item.UserId == userId && item.CourseId == module.CourseId && item.IsCompleted);

            return Ok(new
            {
                progress.ModuleId,
                progress.LastPositionSeconds,
                progress.WatchedRatio,
                progress.IsCompleted,
                CompletedModules = completedModules,
                TotalModules = totalModules,
                CoursePercent = totalModules == 0 ? 0 : completedModules * 100 / totalModules
            });
        }

        /// <summary>
        /// Cours a reprendre, pour le bandeau de la page d'accueil.
        /// </summary>
        /// <remarks>
        /// Endpoint distinct de <c>enrollments</c> : celui-ci interroge Cassandra une fois
        /// par cours inscrit, ce qui est acceptable sur la page de progression mais pas
        /// sur la page d'accueil. Ici le nombre d'appels est borne a <c>limit</c>.
        /// </remarks>
        [HttpGet("continue")]
        public async Task<IActionResult> GetContinueLearning([FromQuery] int limit = 3)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            limit = Math.Clamp(limit, 1, 10);

            var enrollments = await _db.Enrollments
                .Where(enrollment => enrollment.UserId == userId
                    && !enrollment.Course.IsArchived)
                .OrderByDescending(enrollment => enrollment.EnrolledAt)
                .Take(limit)
                .Select(enrollment => new
                {
                    enrollment.CourseId,
                    enrollment.Course.Title,
                    enrollment.Course.Category,
                    enrollment.Course.ThumbnailUrl,
                    enrollment.Course.DurationMinutes,
                    enrollment.EnrolledAt
                })
                .ToListAsync();

            var result = new List<object>(enrollments.Count);
            foreach (var enrollment in enrollments)
            {
                var progressPercent = await CalculateProgressPercentAsync(
                    userId, enrollment.CourseId, enrollment.DurationMinutes);

                result.Add(new
                {
                    enrollment.CourseId,
                    CourseTitle = enrollment.Title,
                    enrollment.Category,
                    enrollment.ThumbnailUrl,
                    enrollment.EnrolledAt,
                    ProgressPercent = progressPercent
                });
            }

            return Ok(result);
        }

        [HttpPost("enroll")]
        public async Task<IActionResult> Enroll([FromBody] EnrollDto dto)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var course = await _db.Courses.FirstOrDefaultAsync(c =>
                c.Id == dto.CourseId && c.IsPublished);
            if (course == null)
                return NotFound(new { message = "Cours introuvable ou non publié." });

            var plan = dto.Plan?.Trim();
            var expectedAmount = plan switch
            {
                "Free" => 0m,
                "Standard" => course.Price,
                "Premium" => course.Price * 1.5m,
                _ => -1m
            };
            if (expectedAmount < 0)
                return BadRequest(new { message = "Plan de cours invalide." });
            // The Free plan only exists for free courses. Nothing limits a Free enrolment to a few
            // modules, so allowing it on a paid course would hand out the whole course for nothing.
            if (plan == "Free" && course.Price > 0)
                return BadRequest(new { message = "Ce cours est payant : choisissez le plan Standard ou Premium." });
            if (Math.Abs(dto.AmountPaid - expectedAmount) > 0.01m)
                return BadRequest(new { message = "Le montant du plan ne correspond pas au cours." });

            var prerequisiteIds = await _db.CoursePrerequisites
                .Where(item => item.CourseId == dto.CourseId)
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
                    var prerequisiteTitle = await _db.Courses
                        .Where(item => item.Id == prerequisiteId)
                        .Select(item => item.Title)
                        .FirstAsync();
                    return Conflict(new { message = $"Terminez d'abord le cours prérequis : {prerequisiteTitle}." });
                }
            }

            var existing = await _db.Enrollments.FirstOrDefaultAsync(e =>
                e.UserId == userId && e.CourseId == dto.CourseId);
            if (existing?.PaymentStatus == "Completed")
                return BadRequest(new { message = "Déjà inscrit à ce cours" });

            if (expectedAmount > 0)
            {
                if (DemoPaymentsBlocked)
                    return StatusCode(StatusCodes.Status503ServiceUnavailable,
                        new { message = "Le paiement en ligne n'est pas encore disponible pour ce cours." });

                var payment = _paymentGateway.CreateCheckoutSession(new PaymentRequest
                {
                    CourseId = dto.CourseId,
                    UserId = userId,
                    CourseTitle = course.Title,
                    Plan = plan!,
                    Amount = expectedAmount,
                    Currency = "DZD"
                });

                if (!payment.IsSuccess)
                    return BadRequest(new { message = payment.ErrorMessage ?? "Paiement refusé." });

                var pendingEnrollment = existing ?? new Enrollment
                {
                    UserId = userId,
                    CourseId = dto.CourseId
                };
                pendingEnrollment.Plan = plan!;
                pendingEnrollment.AmountPaid = expectedAmount;
                pendingEnrollment.PaymentStatus = "Pending";
                pendingEnrollment.PaymentId = payment.PaymentId;
                if (existing is null)
                    _db.Enrollments.Add(pendingEnrollment);
                await _db.SaveChangesAsync();

                return Ok(new
                {
                    paymentRequired = true,
                    paymentId = payment.PaymentId,
                    checkoutUrl = payment.CheckoutUrl,
                    status = payment.Status
                });
            }

            var freeEnrollment = existing ?? new Enrollment
            {
                UserId = userId,
                CourseId = dto.CourseId
            };
            freeEnrollment.Plan = plan!;
            freeEnrollment.AmountPaid = expectedAmount;
            freeEnrollment.PaymentStatus = "Completed";
            freeEnrollment.PaymentId = null;
            if (existing is null)
                _db.Enrollments.Add(freeEnrollment);
            var notification = new Notification
            {
                UserId = userId,
                Title = "Inscription confirmée",
                Message = $"Vous êtes maintenant inscrit au cours « {course.Title} »."
            };
            _db.Notifications.Add(notification);
            await _db.SaveChangesAsync();
            await _notificationDispatcher.SendAsync(notification);

            var activity = new UserActivityEvent
            {
                UserId = userId,
                SessionId = dto.SessionId,
                CourseId = dto.CourseId,
                ActionType = "course_enrolled",
                PageUrl = $"/courses/{dto.CourseId}",
                DeviceType = "web"
            };
            await PublishActivityAsync(activity);

            return Ok(new { message = "Inscription réussie" });
        }

        [HttpPost("confirm-payment")]
        public async Task<IActionResult> ConfirmPayment([FromBody] ConfirmPaymentDto dto)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var enrollment = await _db.Enrollments.FirstOrDefaultAsync(item =>
                item.UserId == userId && item.CourseId == dto.CourseId && item.PaymentId == dto.PaymentId);
            if (enrollment is null)
                return NotFound(new { message = "Session de paiement introuvable." });
            if (enrollment.PaymentStatus == "Completed")
                return Ok(new { message = "Paiement déjà confirmé." });

            if (DemoPaymentsBlocked)
                return StatusCode(StatusCodes.Status503ServiceUnavailable,
                    new { message = "Le paiement en ligne n'est pas disponible." });

            var payment = _paymentGateway.ValidatePayment(dto.PaymentId);
            if (!payment.IsSuccess || payment.Status != "Paid")
                return Conflict(new { message = "Le paiement n'est pas confirmé." });

            enrollment.PaymentStatus = "Completed";
            enrollment.PaymentId = dto.PaymentId;
            var courseTitle = await _db.Courses
                .Where(course => course.Id == enrollment.CourseId)
                .Select(course => course.Title)
                .FirstAsync();
            var notification = new Notification
            {
                UserId = userId,
                Title = "Inscription confirmée",
                Message = $"Votre paiement est confirmé. Vous êtes inscrit au cours « {courseTitle} »."
            };
            _db.Notifications.Add(notification);
            await _db.SaveChangesAsync();
            await _notificationDispatcher.SendAsync(notification);
            return Ok(new { message = "Paiement confirmé." });
        }

        [HttpPost("log")]
        public async Task<IActionResult> LogActivity([FromBody] ActivityLogDto dto)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var activity = new UserActivityEvent
            {
                UserId = userId,
                SessionId = dto.SessionId,
                CourseId = dto.CourseId,
                ActionType = dto.ActionType,
                DurationSec = dto.DurationSec,
                PageUrl = dto.PageUrl,
                DeviceType = dto.DeviceType
            };
            if (dto.ActionType == "module_completed")
            {
                var notification = new Notification
                {
                    UserId = userId,
                    Title = "Module terminé",
                    Message = "Votre progression a été mise à jour après la fin du module."
                };
                _db.Notifications.Add(notification);
                await _db.SaveChangesAsync();
                await _notificationDispatcher.SendAsync(notification);
            }
            await PublishActivityAsync(activity);

            return Ok();
        }

        [HttpGet("{courseId:guid}")]
        public async Task<IActionResult> GetProgress(Guid courseId)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var totalTime = await _activityRepo
                .GetTotalTimeOnCourseAsync(userId, courseId);

            return Ok(new { totalTimeSeconds = totalTime });
        }

        [HttpGet("history")]
        public async Task<IActionResult> GetHistory()
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            var courseIds = await _db.Enrollments
                .Where(enrollment => enrollment.UserId == userId)
                .Select(enrollment => enrollment.CourseId)
                .ToListAsync();
            var activities = await _activityRepo
                .GetUserActivitiesAsync(userId, courseIds, 20);

            return Ok(activities);
        }

        /// <summary>
        /// Percentage shown for a course: completed modules / modules. This matches the learning
        /// page. Courses without modules fall back to time spent against the planned duration.
        /// </summary>
        private async Task<int> CalculateProgressPercentAsync(Guid userId, Guid courseId, int durationMinutes)
        {
            var totalModules = await _db.Modules.CountAsync(module => module.CourseId == courseId);
            if (totalModules > 0)
            {
                var completedModules = await _db.ModuleProgresses.CountAsync(progress =>
                    progress.UserId == userId && progress.CourseId == courseId && progress.IsCompleted);
                return Math.Clamp((int)Math.Round(completedModules * 100d / totalModules), 0, 100);
            }

            var totalTimeSeconds = await _activityRepo.GetTotalTimeOnCourseAsync(userId, courseId);
            var expectedTimeSeconds = Math.Max(durationMinutes * 60, 1);
            return Math.Clamp((int)Math.Round(totalTimeSeconds * 100d / expectedTimeSeconds), 0, 100);
        }

        private async Task PublishActivityAsync(UserActivityEvent activity)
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
    }

    public class ModuleProgressDto
    {
        public Guid ModuleId { get; set; }
        public int PositionSeconds { get; set; }

        /// <summary>Fraction visionnee, de 0 a 1.</summary>
        public double WatchedRatio { get; set; }

        /// <summary>Validation explicite par l'apprenant, sans attendre les 90 %.</summary>
        public bool MarkCompleted { get; set; }
    }

    public class ActivityLogDto
    {
        public Guid CourseId { get; set; }
        public Guid SessionId { get; set; }
        public string ActionType { get; set; } = string.Empty;
        public int DurationSec { get; set; }
        public string PageUrl { get; set; } = string.Empty;
        public string DeviceType { get; set; } = "web";
    }

    public class EnrollDto
    {
        public Guid CourseId { get; set; }
        public Guid SessionId { get; set; }
        public string? Plan { get; set; }
        public decimal AmountPaid { get; set; }
    }

    public class ConfirmPaymentDto
    {
        public Guid CourseId { get; set; }
        public string PaymentId { get; set; } = string.Empty;
    }
}