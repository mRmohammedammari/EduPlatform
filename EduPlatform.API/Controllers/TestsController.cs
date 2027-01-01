using EduPlatform.Core.Exercises;
using EduPlatform.Core.Models;
using EduPlatform.BigData.Kafka;
using EduPlatform.Data.Cassandra.Repositories;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using EduPlatform.API.Hubs;
using EduPlatform.API.Services;

namespace EduPlatform.API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class TestsController : ControllerBase
    {
        private readonly EduDbContext _db;
        private readonly TestResultRepository _testRepo;
        private readonly ActivityRepository _activityRepo;
        private readonly EventProducer _eventProducer;
        private readonly IHubContext<NotificationsHub> _notificationsHub;
        private readonly NotificationDispatcher _notificationDispatcher;

        public TestsController(
            EduDbContext db,
            TestResultRepository testRepo,
            ActivityRepository activityRepo,
            EventProducer eventProducer,
            IHubContext<NotificationsHub> notificationsHub,
            NotificationDispatcher notificationDispatcher)
        {
            _db = db;
            _testRepo = testRepo;
            _activityRepo = activityRepo;
            _eventProducer = eventProducer;
            _notificationsHub = notificationsHub;
            _notificationDispatcher = notificationDispatcher;
        }

        [HttpGet("{courseId:guid}")]
        public async Task<IActionResult> GetQuestions(Guid courseId)
        {
            if (!await IsEnrolledAsync(courseId))
                return Forbid();

            var questions = await _db.Questions
                .Where(q => q.CourseId == courseId)
                .OrderBy(q => q.Id)
                .ToListAsync();

            // The solution is never sent: interactive exercises only expose their (shuffled) material.
            return Ok(questions.Select(q =>
            {
                var type = QuestionTypes.Canonical(q.Type) ?? QuestionTypes.SingleChoice;
                return new
                {
                    q.Id,
                    q.Text,
                    type,
                    options = QuestionTypes.IsInteractive(type) ? new List<string>() : q.Options,
                    config = QuestionTypes.IsInteractive(type)
                        ? ExerciseEngine.BuildStudentConfig(type, q.Config)
                        : null,
                    q.Points
                };
            }));
        }

        [HttpGet("{courseId:guid}/manage")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> GetQuestionsForManagement(Guid courseId)
        {
            if (!await CanManageCourseAsync(courseId))
                return Forbid();

            return Ok(await _db.Questions
                .Where(q => q.CourseId == courseId)
                .OrderBy(q => q.Id)
                .ToListAsync());
        }

        [HttpPost("{courseId:guid}/questions")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> CreateQuestion(
            Guid courseId,
            [FromBody] QuestionDto dto)
        {
            if (!await CanManageCourseAsync(courseId))
                return Forbid();
            var question = new Question { CourseId = courseId };
            var error = ApplyQuestionDto(question, dto);
            if (error != null)
                return BadRequest(new { message = error });

            _db.Questions.Add(question);
            await _db.SaveChangesAsync();
            return Ok(question);
        }

        [HttpPut("{courseId:guid}/questions/{questionId:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> UpdateQuestion(
            Guid courseId,
            Guid questionId,
            [FromBody] QuestionDto dto)
        {
            if (!await CanManageCourseAsync(courseId))
                return Forbid();
            var question = await _db.Questions.FirstOrDefaultAsync(q =>
                q.Id == questionId && q.CourseId == courseId);
            if (question == null)
                return NotFound();

            var error = ApplyQuestionDto(question, dto);
            if (error != null)
                return BadRequest(new { message = error });

            await _db.SaveChangesAsync();
            return Ok(question);
        }

        [HttpDelete("{courseId:guid}/questions/{questionId:guid}")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> DeleteQuestion(Guid courseId, Guid questionId)
        {
            if (!await CanManageCourseAsync(courseId))
                return Forbid();

            var question = await _db.Questions.FirstOrDefaultAsync(q =>
                q.Id == questionId && q.CourseId == courseId);
            if (question == null)
                return NotFound();

            _db.Questions.Remove(question);
            await _db.SaveChangesAsync();
            return NoContent();
        }

        /// <summary>Validates the DTO and copies it on the question. Returns an error message, or null when valid.</summary>
        private static string? ApplyQuestionDto(Question question, QuestionDto dto)
        {
            var type = QuestionTypes.Canonical(dto.Type);
            if (type == null)
                return "Type de question inconnu.";
            if (string.IsNullOrWhiteSpace(dto.Text))
                return "L'énoncé de la question est obligatoire.";
            if (dto.Text.Length > 1000)
                return "L'énoncé est trop long (1000 caractères maximum).";

            if (type == QuestionTypes.SingleChoice)
            {
                if (dto.Options.Count < 2 || !dto.Options.Contains(dto.CorrectAnswer))
                    return "La question doit avoir au moins deux options et une bonne réponse valide.";
                question.Options = dto.Options;
                question.CorrectAnswer = dto.CorrectAnswer;
                question.Config = string.Empty;
            }
            else
            {
                var validation = ExerciseEngine.Validate(type, dto.Config);
                if (!validation.Ok)
                    return validation.Error;
                question.Options = new List<string>();
                question.CorrectAnswer = string.Empty;
                question.Config = validation.Config;
            }

            question.Type = type;
            question.Text = dto.Text.Trim();
            question.Points = Math.Clamp(dto.Points, 1, 100);
            return null;
        }

        private async Task<bool> CanManageCourseAsync(Guid courseId)
        {
            if (User.IsInRole("Admin"))
                return await _db.Courses.AnyAsync(c => c.Id == courseId);

            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            return await _db.Courses.AnyAsync(c =>
                c.Id == courseId && c.InstructorId == userId);
        }

        private async Task<bool> IsEnrolledAsync(Guid courseId)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            return await _db.Enrollments.AnyAsync(e =>
                e.UserId == userId && e.CourseId == courseId
                && e.PaymentStatus == "Completed");
        }

        /// <summary>Bounds best-effort side calls (Cassandra/Kafka) so an unreachable broker can't hang the request.</summary>
        private static async Task WithTimeoutAsync(Task task, int seconds = 3)
        {
            var completed = await Task.WhenAny(task, Task.Delay(TimeSpan.FromSeconds(seconds)));
            if (completed != task)
                throw new TimeoutException();
            await task;
        }

        [HttpPost("{courseId:guid}/submit")]
        public async Task<IActionResult> Submit(
            Guid courseId,
            [FromBody] TestSubmissionDto submission)
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);

            if (!await IsEnrolledAsync(courseId))
                return Forbid();

            if (!await _db.Courses.AnyAsync(course =>
                course.Id == courseId && course.IsPublished))
                return NotFound();

            var questions = await _db.Questions
                .Where(q => q.CourseId == courseId)
                .ToListAsync();

            decimal totalScore = 0;
            decimal maxScore = questions.Sum(q => q.Points);

            var grades = new Dictionary<Guid, ExerciseGrade>();
            foreach (var question in questions)
            {
                submission.Answers.TryGetValue(question.Id.ToString(), out var answer);
                var grade = GradeQuestion(question, answer);
                grades[question.Id] = grade;
                totalScore += grade.Earned;
            }

            bool passed = maxScore > 0 && (totalScore / maxScore) >= 0.6m;

            var result = new TestResult
            {
                CourseId = courseId,
                UserId = userId,
                TakenAt = DateTime.UtcNow,
                Score = totalScore,
                MaxScore = maxScore,
                Passed = passed,
                // Only answers to real questions of this course, bounded in size.
                Answers = submission.Answers
                    .Where(pair => questions.Any(q => q.Id.ToString() == pair.Key))
                    .ToDictionary(
                        pair => pair.Key,
                        pair => (pair.Value ?? string.Empty).Length > ExerciseEngine.MaxAnswerLength
                            ? pair.Value![..ExerciseEngine.MaxAnswerLength]
                            : pair.Value ?? string.Empty)
            };
            await _testRepo.SaveResultAsync(result);

            var notification = new Notification
            {
                UserId = userId,
                Title = passed ? "Test réussi" : "Test terminé",
                Message = $"Votre score est de {totalScore}/{maxScore} ({(maxScore > 0 ? Math.Round(totalScore / maxScore * 100, 1) : 0)} %)."
            };
            _db.Notifications.Add(notification);
            await _db.SaveChangesAsync();
            await _notificationDispatcher.SendAsync(notification);

            var activity = new UserActivityEvent
            {
                UserId = userId,
                SessionId = submission.SessionId,
                CourseId = courseId,
                ActionType = "quiz_attempt",
                PageUrl = $"/courses/{courseId}/test",
                DeviceType = "web"
            };
            try { await WithTimeoutAsync(_activityRepo.LogActivityAsync(activity)); } catch { }
            _ = Task.Run(async () =>
            {
                try { await WithTimeoutAsync(_eventProducer.PublishActivityAsync(activity)); } catch { }
                try { await WithTimeoutAsync(_eventProducer.PublishTestResultAsync(result)); } catch { }
            });

            var details = questions.Select(question =>
            {
                submission.Answers.TryGetValue(question.Id.ToString(), out var userAnswer);
                var type = QuestionTypes.Canonical(question.Type) ?? QuestionTypes.SingleChoice;
                var interactive = QuestionTypes.IsInteractive(type);
                var grade = grades[question.Id];
                return new
                {
                    questionId = question.Id,
                    text = question.Text,
                    type,
                    options = question.Options,
                    userAnswer,
                    correctAnswer = question.CorrectAnswer,
                    isCorrect = grade.IsCorrect,
                    points = question.Points,
                    earnedPoints = grade.Earned,
                    config = interactive ? ExerciseEngine.Solution(question.Config) : (System.Text.Json.JsonElement?)null
                };
            }).ToList();

            return Ok(new
            {
                score = totalScore,
                maxScore,
                passed,
                percentage = maxScore > 0
                    ? Math.Round((totalScore / maxScore) * 100, 1)
                    : 0,
                details
            });
        }

        private static ExerciseGrade GradeQuestion(Question question, string? answer)
        {
            var type = QuestionTypes.Canonical(question.Type) ?? QuestionTypes.SingleChoice;
            if (QuestionTypes.IsInteractive(type))
                return ExerciseEngine.Grade(type, question.Config, answer, question.Points);

            var correct = answer == question.CorrectAnswer;
            return new ExerciseGrade(correct ? question.Points : 0, correct, correct ? 1 : 0, 1);
        }

        [HttpGet("{courseId:guid}/analytics")]
        [Authorize(Roles = "Instructor,Admin")]
        public async Task<IActionResult> GetAnalytics(Guid courseId)
        {
            if (!await CanManageCourseAsync(courseId))
                return Forbid();

            var results = await _testRepo.GetResultsByCourseAsync(courseId);

            return Ok(new
            {
                totalAttempts = results.Count,
                averageScore = results.Any()
                    ? results.Where(r => r.MaxScore > 0)
                        .Select(r => (double)(r.Score / r.MaxScore * 100))
                        .DefaultIfEmpty()
                        .Average()
                    : 0,
                passRate = results.Any()
                    ? (double)results.Count(r => r.Passed) / results.Count * 100
                    : 0
            });
        }
    }

    public class TestSubmissionDto
    {
        public Guid SessionId { get; set; }
        public Dictionary<string, string> Answers { get; set; } = new();
    }

    public class QuestionDto
    {
        public string Text { get; set; } = string.Empty;
        public List<string> Options { get; set; } = new();
        public string CorrectAnswer { get; set; } = string.Empty;
        /// <summary>SingleChoice (default), Matching, Ordering or FillBlanks.</summary>
        public string Type { get; set; } = QuestionTypes.SingleChoice;
        /// <summary>JSON description of an interactive exercise (see EduPlatform.Core.Exercises).</summary>
        public string? Config { get; set; }
        public int Points { get; set; } = 1;
    }
}