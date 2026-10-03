using EduPlatform.API.Services;
using EduPlatform.Core.Models;
using EduPlatform.Core.Services;
using EduPlatform.Data.SqlServer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Stripe;
using Stripe.Checkout;

namespace EduPlatform.API.Controllers;

[ApiController]
[Route("api/webhooks/stripe")]
[AllowAnonymous]
public sealed class StripeWebhookController : ControllerBase
{
    private readonly EduDbContext _db;
    private readonly NotificationDispatcher _notifications;
    private readonly IConfiguration _configuration;
    private readonly ILogger<StripeWebhookController> _logger;

    public StripeWebhookController(
        EduDbContext db,
        NotificationDispatcher notifications,
        IConfiguration configuration,
        ILogger<StripeWebhookController> logger)
    {
        _db = db;
        _notifications = notifications;
        _configuration = configuration;
        _logger = logger;
    }

    [HttpPost]
    [IgnoreAntiforgeryToken]
    [RequestSizeLimit(1_000_000)]
    [Consumes("application/json")]
    public async Task<IActionResult> Receive(CancellationToken cancellationToken)
    {
        var secret = _configuration["Stripe:WebhookSecret"];
        var signature = Request.Headers["Stripe-Signature"].ToString();
        if (string.IsNullOrWhiteSpace(secret) || string.IsNullOrWhiteSpace(signature))
            return BadRequest(new { message = "Stripe webhook is not configured or signature is missing." });

        using var reader = new StreamReader(Request.Body);
        var payload = await reader.ReadToEndAsync(cancellationToken);
        Event stripeEvent;
        try
        {
            stripeEvent = EventUtility.ConstructEvent(payload, signature, secret);
        }
        catch (StripeException exception)
        {
            _logger.LogWarning(exception, "Rejected Stripe webhook with an invalid signature.");
            return BadRequest(new { message = "Invalid Stripe signature." });
        }

        if (!string.Equals(stripeEvent.Type, "checkout.session.completed", StringComparison.Ordinal))
            return Ok();

        if (stripeEvent.Data.Object is not Session session ||
            !string.Equals(session.PaymentStatus, "paid", StringComparison.OrdinalIgnoreCase))
            return Ok();

        if (!Guid.TryParse(session.Metadata.GetValueOrDefault("user_id"), out var userId) ||
            !Guid.TryParse(session.Metadata.GetValueOrDefault("course_id"), out var courseId))
            return BadRequest(new { message = "Checkout metadata is invalid." });

        var enrollment = await _db.Enrollments.FirstOrDefaultAsync(item =>
            item.UserId == userId && item.CourseId == courseId && item.PaymentId == session.Id,
            cancellationToken);
        if (enrollment is null)
            return NotFound();
        if (enrollment.PaymentStatus == "Completed")
            return Ok();

        var expectedCurrency = _configuration["Stripe:Currency"] ?? "dzd";
        var paidAmount = (session.AmountTotal ?? 0) / 100m;
        if (!string.Equals(session.Currency, expectedCurrency, StringComparison.OrdinalIgnoreCase) ||
            Math.Abs(paidAmount - enrollment.AmountPaid) > 0.01m)
        {
            _logger.LogError(
                "Stripe checkout {PaymentId} amount/currency did not match enrollment {UserId}/{CourseId}.",
                session.Id,
                userId,
                courseId);
            return BadRequest(new { message = "Payment amount or currency mismatch." });
        }

        enrollment.PaymentStatus = "Completed";
        var courseTitle = await _db.Courses
            .Where(course => course.Id == courseId)
            .Select(course => course.Title)
            .FirstAsync(cancellationToken);
        var notification = new Notification
        {
            UserId = userId,
            Title = "Inscription confirmée",
            Message = $"Votre paiement est confirmé. Vous êtes inscrit au cours « {courseTitle} »."
        };
        _db.Notifications.Add(notification);
        await _db.SaveChangesAsync(cancellationToken);
        await _notifications.SendAsync(notification);
        return Ok();
    }
}
