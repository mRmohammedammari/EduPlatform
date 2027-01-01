using EduPlatform.Core.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using System.Collections.Generic;
using System.Reflection.Emit;

namespace EduPlatform.Data.SqlServer
{
    public class EduDbContext : DbContext
    {
        public EduDbContext(DbContextOptions<EduDbContext> options) : base(options) { }

        public DbSet<User> Users { get; set; }
        public DbSet<Course> Courses { get; set; }
        public DbSet<Module> Modules { get; set; }
        public DbSet<CourseResource> CourseResources { get; set; }
        public DbSet<CoursePrerequisite> CoursePrerequisites { get; set; }
        public DbSet<Enrollment> Enrollments { get; set; }
        public DbSet<Question> Questions { get; set; }
        public DbSet<Notification> Notifications { get; set; }
        public DbSet<RefreshToken> RefreshTokens { get; set; }
        public DbSet<CourseCategory> CourseCategories { get; set; }
        public DbSet<CourseReview> CourseReviews { get; set; }
        public DbSet<CourseReviewReport> CourseReviewReports { get; set; }
        public DbSet<ModuleProgress> ModuleProgresses { get; set; }
        public DbSet<AuditLog> AuditLogs { get; set; }
        public DbSet<LearningActivity> LearningActivities { get; set; }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            modelBuilder.Entity<User>(entity =>
            {
                entity.HasKey(u => u.Id);
                entity.HasIndex(u => u.Email).IsUnique();
                entity.Property(u => u.Email).IsRequired().HasMaxLength(200);
                entity.Property(u => u.PasswordHash).IsRequired();
                entity.Property(u => u.Role).HasConversion<string>();
                entity.Property(u => u.NotificationsEnabled).HasDefaultValue(true);
            });

            modelBuilder.Entity<Course>(entity =>
            {
                entity.HasKey(c => c.Id);
                entity.Property(c => c.Title).IsRequired().HasMaxLength(300);
                entity.Property(c => c.Price).HasPrecision(10, 2);
                entity.Property(c => c.Status).HasConversion<string>();
                entity.HasMany(c => c.Modules)
                      .WithOne(m => m.Course)
                      .HasForeignKey(m => m.CourseId);
            });

            modelBuilder.Entity<Module>(entity =>
            {
                entity.HasKey(m => m.Id);
                entity.Property(m => m.Title).IsRequired().HasMaxLength(300);
            });

            modelBuilder.Entity<CourseResource>(entity =>
            {
                entity.HasKey(resource => resource.Id);
                entity.Property(resource => resource.FileName).IsRequired().HasMaxLength(255);
                entity.Property(resource => resource.StoredFileName).IsRequired().HasMaxLength(255);
                entity.Property(resource => resource.ContentType).IsRequired().HasMaxLength(150);
                entity.HasIndex(resource => resource.CourseId);
                entity.HasOne(resource => resource.Course)
                    .WithMany(course => course.Resources)
                    .HasForeignKey(resource => resource.CourseId)
                    .OnDelete(DeleteBehavior.Cascade);
            });

            modelBuilder.Entity<CoursePrerequisite>(entity =>
            {
                entity.HasKey(prerequisite => new { prerequisite.CourseId, prerequisite.PrerequisiteCourseId });
                entity.HasOne(prerequisite => prerequisite.Course)
                    .WithMany()
                    .HasForeignKey(prerequisite => prerequisite.CourseId)
                    .OnDelete(DeleteBehavior.Cascade);
                entity.HasOne(prerequisite => prerequisite.PrerequisiteCourse)
                    .WithMany()
                    .HasForeignKey(prerequisite => prerequisite.PrerequisiteCourseId)
                    .OnDelete(DeleteBehavior.Restrict);
            });

            modelBuilder.Entity<Enrollment>(entity =>
            {
                entity.HasKey(e => new { e.UserId, e.CourseId });
                entity.Property(e => e.AmountPaid).HasPrecision(10, 2);
                entity.Property(e => e.PaymentId).HasMaxLength(200);
                var paymentIdIndex = entity.HasIndex(e => e.PaymentId).IsUnique();
                if (Database.IsSqlServer())
                    paymentIdIndex.HasFilter("[PaymentId] IS NOT NULL");
                else if (string.Equals(
                    Database.ProviderName,
                    "Npgsql.EntityFrameworkCore.PostgreSQL",
                    StringComparison.Ordinal))
                    paymentIdIndex.HasFilter("\"PaymentId\" IS NOT NULL");
                entity.HasOne(e => e.User)
                      .WithMany(u => u.Enrollments)
                      .HasForeignKey(e => e.UserId);
                entity.HasOne(e => e.Course)
                      .WithMany(c => c.Enrollments)
                      .HasForeignKey(e => e.CourseId);
            });

            modelBuilder.Entity<Question>(entity =>
            {
                entity.HasKey(q => q.Id);
                entity.Property(q => q.Text).IsRequired();
                entity.Property(q => q.Options)
                      .HasConversion(
                          v => string.Join(',', v),
                          v => v.Split(',', StringSplitOptions.RemoveEmptyEntries).ToList())
                      .Metadata.SetValueComparer(new ValueComparer<List<string>>(
                          (left, right) => left != null && right != null && left.SequenceEqual(right),
                          value => value == null
                              ? 0
                              : value.Aggregate(0, (hash, item) => HashCode.Combine(hash, item.GetHashCode())),
                          value => value == null ? new List<string>() : value.ToList()));
            });

            modelBuilder.Entity<LearningActivity>(entity =>
            {
                entity.HasKey(a => a.Id);
                entity.Property(a => a.Title).IsRequired().HasMaxLength(200);
                entity.Property(a => a.Template).IsRequired().HasMaxLength(40);
                entity.Property(a => a.Content).IsRequired();
                entity.HasIndex(a => a.OwnerId);
            });

            modelBuilder.Entity<Notification>(entity =>
            {
                entity.HasKey(notification => notification.Id);
                entity.Property(notification => notification.Title).IsRequired().HasMaxLength(200);
                entity.Property(notification => notification.Message).IsRequired().HasMaxLength(2000);
                entity.HasIndex(notification => new { notification.UserId, notification.CreatedAt });
            });

            modelBuilder.Entity<RefreshToken>(entity =>
            {
                entity.HasKey(r => r.Id);
                entity.Property(r => r.Token).IsRequired().HasMaxLength(200);
                entity.Property(r => r.RevokedAt).IsConcurrencyToken();
                entity.HasIndex(r => r.Token).IsUnique();
                entity.HasOne(r => r.User)
                      .WithMany()
                      .HasForeignKey(r => r.UserId);
            });

            modelBuilder.Entity<CourseCategory>(entity =>
            {
                entity.HasKey(category => category.Id);
                entity.Property(category => category.Name).IsRequired().HasMaxLength(100);
                entity.HasIndex(category => category.Name).IsUnique();
            });

            modelBuilder.Entity<CourseReview>(entity =>
            {
                entity.HasKey(review => review.Id);
                entity.Property(review => review.Comment).HasMaxLength(2000);
                entity.HasIndex(review => new { review.CourseId, review.UserId }).IsUnique();
                entity.HasOne(review => review.Course)
                    .WithMany()
                    .HasForeignKey(review => review.CourseId);
                entity.HasOne(review => review.User)
                    .WithMany()
                    .HasForeignKey(review => review.UserId);
            });

            modelBuilder.Entity<CourseReviewReport>(entity =>
            {
                entity.HasKey(report => report.Id);
                entity.Property(report => report.Reason).IsRequired().HasMaxLength(1000);
                entity.HasIndex(report => new { report.ReviewId, report.ReporterId }).IsUnique();
                entity.HasOne(report => report.Review)
                    .WithMany()
                    .HasForeignKey(report => report.ReviewId)
                    .OnDelete(DeleteBehavior.Cascade);
                entity.HasOne(report => report.Reporter)
                    .WithMany()
                    .HasForeignKey(report => report.ReporterId)
                    .OnDelete(DeleteBehavior.Restrict);
            });

            modelBuilder.Entity<ModuleProgress>(entity =>
            {
                entity.HasKey(progress => progress.Id);

                // Un seul enregistrement par couple apprenant/module.
                entity.HasIndex(progress => new { progress.UserId, progress.ModuleId }).IsUnique();

                // Index de lecture pour la barre laterale d'un cours.
                entity.HasIndex(progress => new { progress.UserId, progress.CourseId });

                entity.HasOne(progress => progress.Module)
                    .WithMany()
                    .HasForeignKey(progress => progress.ModuleId)
                    .OnDelete(DeleteBehavior.Cascade);

                // Restrict cote utilisateur : la suppression d'un compte doit etre
                // un acte explicite, pas un effet de bord d'une cascade.
                entity.HasOne(progress => progress.User)
                    .WithMany()
                    .HasForeignKey(progress => progress.UserId)
                    .OnDelete(DeleteBehavior.Restrict);
            });

            modelBuilder.Entity<AuditLog>(entity =>
            {
                entity.HasKey(log => log.Id);
                entity.Property(log => log.Action).IsRequired().HasMaxLength(100);
                entity.Property(log => log.EntityType).IsRequired().HasMaxLength(100);
                entity.Property(log => log.EntityId).IsRequired().HasMaxLength(100);
                entity.Property(log => log.Details).HasMaxLength(2000);
                entity.HasIndex(log => log.CreatedAt);
                entity.HasIndex(log => new { log.EntityType, log.EntityId });
            });
        }
    }
}