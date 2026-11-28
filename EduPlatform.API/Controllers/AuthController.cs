using EduPlatform.API.Services;
using EduPlatform.Core.Models;
using EduPlatform.Core.Services;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using System.ComponentModel.DataAnnotations;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace EduPlatform.API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class AuthController : ControllerBase
    {
        private readonly EduDbContext _db;
        private readonly AuthService _auth;
        private readonly ILoginAttemptProtector _loginAttempts;

        public AuthController(EduDbContext db, AuthService auth, ILoginAttemptProtector loginAttempts)
        {
            _db = db;
            _auth = auth;
            _loginAttempts = loginAttempts;
        }

        [HttpGet("me")]
        [Authorize]
        public async Task<IActionResult> GetMe()
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var user = await _db.Users.AsNoTracking().FirstOrDefaultAsync(item => item.Id == userId);
            if (user is null)
                return NotFound();

            return Ok(new { user.FirstName, user.LastName, user.Email, user.Role, user.CreatedAt });
        }

        [HttpGet("me/export")]
        [Authorize]
        public async Task<IActionResult> ExportMyData()
        {
            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var user = await _db.Users.AsNoTracking().FirstOrDefaultAsync(item => item.Id == userId);
            if (user is null)
                return NotFound();

            var export = new
            {
                exportedAt = DateTime.UtcNow,
                profile = new { user.Id, user.Email, user.FirstName, user.LastName, user.Role, user.CreatedAt },
                enrollments = await _db.Enrollments.AsNoTracking()
                    .Where(item => item.UserId == userId)
                    .Select(item => new { item.CourseId, courseTitle = item.Course.Title, item.EnrolledAt, item.Plan, item.AmountPaid })
                    .ToListAsync(),
                progress = await _db.ModuleProgresses.AsNoTracking()
                    .Where(item => item.UserId == userId)
                    .Select(item => new { item.CourseId, item.ModuleId, item.IsCompleted, item.LastPositionSeconds, item.WatchedRatio, item.UpdatedAt })
                    .ToListAsync(),
                reviews = await _db.CourseReviews.AsNoTracking()
                    .Where(item => item.UserId == userId)
                    .Select(item => new { item.CourseId, item.Rating, item.Comment, item.CreatedAt })
                    .ToListAsync(),
                notifications = await _db.Notifications.AsNoTracking()
                    .Where(item => item.UserId == userId)
                    .OrderByDescending(item => item.CreatedAt)
                    .Select(item => new { item.Title, item.Message, item.IsRead, item.CreatedAt })
                    .ToListAsync()
            };

            var json = JsonSerializer.Serialize(export, new JsonSerializerOptions { WriteIndented = true });
            return File(System.Text.Encoding.UTF8.GetBytes(json), "application/json", "eduplatform-my-data.json");
        }

        [HttpPost("register")]
        [EnableRateLimiting("authentication")]
        [ProducesResponseType(StatusCodes.Status429TooManyRequests)]
        public async Task<IActionResult> Register([FromBody] RegisterDto dto)
        {
            var normalizedEmail = dto.Email.Trim().ToLowerInvariant();
            if (_db.Users.Any(user => user.Email.ToLower() == normalizedEmail))
                return BadRequest(new { message = "Email déjà utilisé" });

            var user = new User
            {
                Email = normalizedEmail,
                PasswordHash = _auth.HashPassword(dto.Password),
                FirstName = dto.FirstName,
                LastName = dto.LastName,
                Role = UserRole.Student
            };

            _db.Users.Add(user);
            await _db.SaveChangesAsync();

            var token = _auth.GenerateToken(user);
            var refreshToken = await IssueRefreshTokenAsync(user.Id);
            return Ok(new { token, refreshToken, userId = user.Id, role = user.Role });
        }

        [HttpPost("login")]
        [EnableRateLimiting("authentication")]
        [ProducesResponseType(StatusCodes.Status429TooManyRequests)]
        public async Task<IActionResult> Login([FromBody] LoginDto dto)
        {
            var normalizedEmail = dto.Email.Trim().ToLowerInvariant();
            TimeSpan? lockoutRemaining;
            try
            {
                lockoutRemaining = await _loginAttempts.GetLockoutRemainingAsync(normalizedEmail);
            }
            catch (Exception exception) when (exception is StackExchange.Redis.RedisException
                or TimeoutException)
            {
                return StatusCode(StatusCodes.Status503ServiceUnavailable,
                    new { message = "Connexion temporairement indisponible. Réessayez plus tard." });
            }

            if (lockoutRemaining.HasValue)
                return LoginRateLimited(lockoutRemaining.Value);

            var user = await _db.Users.FirstOrDefaultAsync(item => item.Email.ToLower() == normalizedEmail);

            if (user == null || !_auth.VerifyPassword(dto.Password, user.PasswordHash))
            {
                try
                {
                    lockoutRemaining = await _loginAttempts.RegisterFailureAsync(normalizedEmail);
                }
                catch (Exception exception) when (exception is StackExchange.Redis.RedisException
                    or TimeoutException)
                {
                    return StatusCode(StatusCodes.Status503ServiceUnavailable,
                        new { message = "Connexion temporairement indisponible. Réessayez plus tard." });
                }

                if (lockoutRemaining.HasValue)
                    return LoginRateLimited(lockoutRemaining.Value);

                return Unauthorized(new { message = "Email ou mot de passe incorrect" });
            }

            try
            {
                await _loginAttempts.ResetAsync(normalizedEmail);
            }
            catch (Exception exception) when (exception is StackExchange.Redis.RedisException
                or TimeoutException)
            {
                return StatusCode(StatusCodes.Status503ServiceUnavailable,
                    new { message = "Connexion temporairement indisponible. Réessayez plus tard." });
            }

            if (user.IsSuspended)
                return Unauthorized(new { message = "Ce compte a été suspendu. Contactez un administrateur." });

            var token = _auth.GenerateToken(user);
            var refreshToken = await IssueRefreshTokenAsync(user.Id);
            return Ok(new
            {
                token,
                refreshToken,
                userId = user.Id,
                firstName = user.FirstName,
                role = user.Role
            });
        }

        private IActionResult LoginRateLimited(TimeSpan remaining)
        {
            var retryAfterSeconds = Math.Max(1, (int)Math.Ceiling(remaining.TotalSeconds));
            Response.Headers.RetryAfter = retryAfterSeconds.ToString();
            return StatusCode(StatusCodes.Status429TooManyRequests,
                new { message = "Trop de tentatives de connexion. Réessayez plus tard." });
        }

        [HttpPost("refresh")]
        public async Task<IActionResult> Refresh([FromBody] RefreshDto dto)
        {
            var tokenHash = HashRefreshToken(dto.RefreshToken);
            var existing = await _db.RefreshTokens
                .FirstOrDefaultAsync(r => r.Token == tokenHash || r.Token == dto.RefreshToken);

            if (existing is null || !existing.IsActive)
                return Unauthorized(new { message = "Session expirée, veuillez vous reconnecter." });

            var user = await _db.Users.FindAsync(existing.UserId);
            if (user is null)
                return Unauthorized(new { message = "Session expirée, veuillez vous reconnecter." });

            var token = _auth.GenerateToken(user);
            string refreshToken;
            try
            {
                await using var transaction = _db.Database.IsRelational()
                    ? await _db.Database.BeginTransactionAsync()
                    : null;
                existing.RevokedAt = DateTime.UtcNow;
                existing.Token = tokenHash;
                await _db.SaveChangesAsync();
                refreshToken = await IssueRefreshTokenAsync(user.Id);
                if (transaction is not null)
                    await transaction.CommitAsync();
            }
            catch (DbUpdateConcurrencyException)
            {
                return Unauthorized(new { message = "Session expirée, veuillez vous reconnecter." });
            }

            return Ok(new
            {
                token,
                refreshToken,
                userId = user.Id,
                firstName = user.FirstName,
                role = user.Role
            });
        }

        [HttpPost("logout")]
        public async Task<IActionResult> Logout([FromBody] RefreshDto dto)
        {
            var tokenHash = HashRefreshToken(dto.RefreshToken);
            var existing = await _db.RefreshTokens
                .FirstOrDefaultAsync(r => r.Token == tokenHash || r.Token == dto.RefreshToken);

            if (existing is not null && existing.RevokedAt is null)
            {
                existing.RevokedAt = DateTime.UtcNow;
                existing.Token = tokenHash;
                try
                {
                    await _db.SaveChangesAsync();
                }
                catch (DbUpdateConcurrencyException)
                {
                    // Logout remains idempotent if refresh consumed the token concurrently.
                }
            }

            return Ok();
        }

        [HttpPut("profile")]
        [Authorize]
        public async Task<IActionResult> UpdateProfile([FromBody] UpdateProfileDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.FirstName) || string.IsNullOrWhiteSpace(dto.LastName))
                return BadRequest(new { message = "Le prénom et le nom sont obligatoires." });

            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var user = await _db.Users.FindAsync(userId);
            if (user is null)
                return NotFound();

            user.FirstName = dto.FirstName.Trim();
            user.LastName = dto.LastName.Trim();
            await _db.SaveChangesAsync();

            return Ok(new { user.FirstName, user.LastName });
        }

        [HttpPost("change-password")]
        [Authorize]
        public async Task<IActionResult> ChangePassword([FromBody] ChangePasswordDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.NewPassword) || dto.NewPassword.Length < 6)
                return BadRequest(new { message = "Le nouveau mot de passe doit contenir au moins 6 caractères." });

            var userId = Guid.Parse(User.FindFirst(
                System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
            var user = await _db.Users.FindAsync(userId);
            if (user is null)
                return NotFound();
            if (!_auth.VerifyPassword(dto.CurrentPassword, user.PasswordHash))
                return BadRequest(new { message = "Mot de passe actuel incorrect." });

            user.PasswordHash = _auth.HashPassword(dto.NewPassword);
            await _db.SaveChangesAsync();

            return Ok();
        }

        private async Task<string> IssueRefreshTokenAsync(Guid userId)
        {
            var token = _auth.GenerateRefreshToken();
            var refreshToken = new RefreshToken
            {
                UserId = userId,
                Token = HashRefreshToken(token),
                ExpiresAt = DateTime.UtcNow.AddDays(_auth.GetRefreshTokenExpirationDays())
            };

            _db.RefreshTokens.Add(refreshToken);
            await _db.SaveChangesAsync();
            return token;
        }

        private static string HashRefreshToken(string token)
        {
            return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));
        }
    }

    public class RegisterDto
    {
        [Required, EmailAddress]
        public string Email { get; set; } = string.Empty;
        [Required, MinLength(6)]
        public string Password { get; set; } = string.Empty;
        [Required]
        public string FirstName { get; set; } = string.Empty;
        [Required]
        public string LastName { get; set; } = string.Empty;
    }

    public class LoginDto
    {
        [Required, EmailAddress]
        public string Email { get; set; } = string.Empty;
        [Required]
        public string Password { get; set; } = string.Empty;
    }

    public class RefreshDto
    {
        public string RefreshToken { get; set; } = string.Empty;
    }

    public class UpdateProfileDto
    {
        public string FirstName { get; set; } = string.Empty;
        public string LastName { get; set; } = string.Empty;
    }

    public class ChangePasswordDto
    {
        public string CurrentPassword { get; set; } = string.Empty;
        public string NewPassword { get; set; } = string.Empty;
    }
}