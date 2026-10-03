using EduPlatform.Core.Services;
using Stripe;
using Stripe.Checkout;

namespace EduPlatform.API.Services;

public sealed class StripePaymentGateway : IPaymentGateway
{
    private readonly string _currency;

    public StripePaymentGateway(IConfiguration configuration)
    {
        StripeConfiguration.ApiKey = configuration["Stripe:SecretKey"]
            ?? throw new InvalidOperationException("Stripe:SecretKey is required when Stripe payments are enabled.");
        _currency = configuration["Stripe:Currency"]?.ToLowerInvariant() ?? "dzd";
        _successUrl = configuration["Stripe:SuccessUrl"]
            ?? "http://localhost:5297/payment/complete?courseId={courseId}&session_id={CHECKOUT_SESSION_ID}";
        _cancelUrl = configuration["Stripe:CancelUrl"] ?? "http://localhost:5297/payment/cancelled";
    }

    private readonly string _successUrl;
    private readonly string _cancelUrl;

    public PaymentResult CreateCheckoutSession(PaymentRequest request)
    {
        if (request.Amount <= 0)
            return new PaymentResult { IsSuccess = false, ErrorMessage = "Le montant du paiement est invalide." };

        var options = new SessionCreateOptions
        {
            Mode = "payment",
            SuccessUrl = request.RedirectUrl ?? _successUrl.Replace("{courseId}", request.CourseId.ToString()),
            CancelUrl = request.CancelUrl ?? _cancelUrl,
            LineItems = new List<SessionLineItemOptions>
            {
                new()
                {
                    Quantity = 1,
                    PriceData = new SessionLineItemPriceDataOptions
                    {
                        Currency = _currency,
                        UnitAmountDecimal = request.Amount * 100,
                        ProductData = new SessionLineItemPriceDataProductDataOptions
                        {
                            Name = request.CourseTitle,
                            Description = $"Plan {request.Plan}"
                        }
                    }
                }
            },
            Metadata = new Dictionary<string, string>
            {
                ["course_id"] = request.CourseId.ToString(),
                ["user_id"] = request.UserId.ToString(),
                ["plan"] = request.Plan
            }
        };

        var session = new SessionService().Create(options);
        return new PaymentResult
        {
            IsSuccess = true,
            PaymentId = session.Id,
            CheckoutUrl = session.Url,
            Amount = request.Amount,
            Currency = _currency.ToUpperInvariant(),
            Status = "Created"
        };
    }

    public PaymentResult ValidatePayment(string paymentId, string? providerReference = null)
    {
        if (string.IsNullOrWhiteSpace(paymentId))
            return new PaymentResult { IsSuccess = false, ErrorMessage = "Identifiant de paiement manquant.", Status = "Failed" };

        var session = new SessionService().Get(paymentId);
        var paid = string.Equals(session.PaymentStatus, "paid", StringComparison.OrdinalIgnoreCase);
        return new PaymentResult
        {
            IsSuccess = paid,
            PaymentId = session.Id,
            Status = paid ? "Paid" : session.PaymentStatus ?? "Pending",
            Currency = session.Currency?.ToUpperInvariant() ?? _currency.ToUpperInvariant(),
            Amount = (session.AmountTotal ?? 0) / 100m
        };
    }
}