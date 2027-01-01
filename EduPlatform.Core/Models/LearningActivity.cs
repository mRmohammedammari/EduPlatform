namespace EduPlatform.Core.Models
{
    /// <summary>
    /// Activite pedagogique autonome (quiz, roue, anagramme, ...) creee a partir d'un modele,
    /// independante des cours. Le contenu est un JSON valide par ActivityContentValidator.
    /// </summary>
    public class LearningActivity
    {
        public Guid Id { get; set; } = Guid.NewGuid();
        public string Title { get; set; } = string.Empty;
        /// <summary>Cle du modele : voir <see cref="EduPlatform.Core.Activities.ActivityTemplates"/>.</summary>
        public string Template { get; set; } = string.Empty;
        public string Content { get; set; } = "{}";
        public Guid OwnerId { get; set; }
        /// <summary>Visible par tous les utilisateurs connectes (sinon : proprietaire et admin).</summary>
        public bool IsPublic { get; set; } = true;
        public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
        public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
    }
}
