using System.Text.Json;
using System.Text.Json.Serialization;

namespace EduPlatform.Web.Services;

/// <summary>Type d'editeur de contenu utilise par un modele d'activite.</summary>
public enum ActivityEditorKind { Lines, Questions, Pairs, Groups, Cloze, Wheel }

public record ActivityTemplateInfo(string Key, string Name, string Description, string Icon, string Color, ActivityEditorKind Editor, string Hint);

public class ActivityQuestion
{
    public string Text { get; set; } = string.Empty;
    public List<ActivityAnswer> Answers { get; set; } = new();
}

public class ActivityAnswer
{
    public string Text { get; set; } = string.Empty;
    public bool Correct { get; set; }
}

public class ActivityPair
{
    public string Left { get; set; } = string.Empty;
    public string Right { get; set; } = string.Empty;
}

public class ActivityGroup
{
    public string Name { get; set; } = string.Empty;
    public List<string> Items { get; set; } = new();
}

/// <summary>Contenu d'une activite. Seuls les champs utiles au modele sont serialises.</summary>
public class ActivityData
{
    public string Mode { get; set; } = "simple";
    public List<string> Items { get; set; } = new();
    public List<ActivityQuestion> Questions { get; set; } = new();
    public List<ActivityPair> Pairs { get; set; } = new();
    public List<ActivityGroup> Groups { get; set; } = new();
    public string Text { get; set; } = string.Empty;
    public List<string> Answers { get; set; } = new();
    public List<string> Distractors { get; set; } = new();

    private static readonly JsonSerializerOptions Options = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true
    };

    public static ActivityData Parse(string? json)
    {
        try { return JsonSerializer.Deserialize<ActivityData>(json ?? "{}", Options) ?? new(); }
        catch (JsonException) { return new(); }
    }

    /// <summary>Retire les lignes vides laissees par l'editeur avant l'envoi.</summary>
    public void Clean()
    {
        Items = Items.Select(i => i.Trim()).Where(i => i.Length > 0).ToList();
        Questions = Questions.Where(q => !string.IsNullOrWhiteSpace(q.Text)).ToList();
        foreach (var q in Questions)
            q.Answers = q.Answers.Where(a => !string.IsNullOrWhiteSpace(a.Text)).ToList();
        Pairs = Pairs.Where(p => !string.IsNullOrWhiteSpace(p.Left) || !string.IsNullOrWhiteSpace(p.Right)).ToList();
        Groups = Groups.Where(g => !string.IsNullOrWhiteSpace(g.Name) || g.Items.Any(i => !string.IsNullOrWhiteSpace(i))).ToList();
        foreach (var g in Groups)
            g.Items = g.Items.Select(i => i.Trim()).Where(i => i.Length > 0).ToList();
        Distractors = Distractors.Select(d => d.Trim()).Where(d => d.Length > 0).ToList();
    }

    /// <summary>JSON envoye a l'API, limite aux champs du modele.</summary>
    public string ToJson(string template)
    {
        object payload = ActivityCatalog.Find(template)?.Editor switch
        {
            ActivityEditorKind.Lines => new { items = Items },
            ActivityEditorKind.Questions => new { questions = Questions },
            ActivityEditorKind.Pairs => new { pairs = Pairs },
            ActivityEditorKind.Groups => new { groups = Groups },
            ActivityEditorKind.Cloze => new { text = Text, answers = Answers, distractors = Distractors },
            ActivityEditorKind.Wheel => Mode == "questions"
                ? new { mode = "questions", questions = Questions }
                : new { mode = "simple", items = Items },
            _ => new { }
        };
        return JsonSerializer.Serialize(payload, Options);
    }
}

public static class ActivityCatalog
{
    public static readonly IReadOnlyList<ActivityTemplateInfo> Templates = new List<ActivityTemplateInfo>
    {
        new("quiz", "Quiz", "Une série de questions à choix multiples. Appuyez sur la bonne réponse pour continuer.", "❓", "#0ea5e9", ActivityEditorKind.Questions, "Chaque question a une seule bonne réponse."),
        new("tv-quiz", "Quiz télévisé", "Un quiz à choix multiples avec un chrono de 20 secondes par question et 3 vies.", "📺", "#6366f1", ActivityEditorKind.Questions, "Chaque question a une seule bonne réponse."),
        new("wheel", "Roue aléatoire", "Faites tourner la roue pour voir quel élément ou quelle question sort.", "🎡", "#f59e0b", ActivityEditorKind.Wheel, "Au moins 3 éléments."),
        new("open-box", "Ouvrir la boîte", "Touchez chaque boîte l'une après l'autre pour l'ouvrir et faire apparaître l'élément.", "🎁", "#ec4899", ActivityEditorKind.Lines, "Un élément par ligne (3 au minimum)."),
        new("anagram", "Anagramme", "Remettez les lettres dans leur position correcte pour déchiffrer le mot ou l'expression.", "🔤", "#10b981", ActivityEditorKind.Lines, "Un mot ou une expression par ligne."),
        new("unjumble", "Démêler", "Remettez les mots dans l'ordre pour reconstituer chaque phrase.", "🧩", "#8b5cf6", ActivityEditorKind.Lines, "Une phrase par ligne (2 mots au minimum)."),
        new("group-sort", "Trier par groupe", "Placez chaque élément dans son groupe correct.", "🗂️", "#14b8a6", ActivityEditorKind.Groups, "2 à 4 groupes, avec leurs éléments."),
        new("match-up", "Apparier", "Associez chaque mot-clé à sa description.", "🔗", "#f43f5e", ActivityEditorKind.Pairs, "Un mot-clé et sa description par ligne."),
        new("flash-cards", "Fiches de révision", "Testez-vous avec des fiches : la réponse est au dos.", "🗒️", "#3b82f6", ActivityEditorKind.Pairs, "Recto (question) et verso (réponse)."),
        new("random-cards", "Cartes aléatoires", "Distribuez des cartes au hasard à partir d'un jeu mélangé.", "🃏", "#ef4444", ActivityEditorKind.Lines, "Une carte par ligne (2 au minimum)."),
        new("complete-sentence", "Complétez la phrase", "Une activité à trous : glissez les mots dans les espaces vides du texte.", "✏️", "#84cc16", ActivityEditorKind.Cloze, "Entourez les mots à cacher de [[doubles crochets]]."),
        new("find-match", "Trouver la correspondance", "Touchez la réponse qui correspond pour l'éliminer, jusqu'à ce que toutes soient parties.", "🎯", "#a855f7", ActivityEditorKind.Pairs, "Un indice et sa réponse par ligne.")
    };

    public static ActivityTemplateInfo? Find(string? key) =>
        Templates.FirstOrDefault(t => string.Equals(t.Key, key, StringComparison.OrdinalIgnoreCase));

    public static string NameOf(string? key) => Find(key)?.Name ?? key ?? string.Empty;
}

public static class ActivityHelpers
{
    public static List<T> Shuffled<T>(IEnumerable<T> source)
    {
        var list = source.ToList();
        for (var i = list.Count - 1; i > 0; i--)
        {
            var j = Random.Shared.Next(i + 1);
            (list[i], list[j]) = (list[j], list[i]);
        }
        return list;
    }

    /// <summary>Melange en garantissant un ordre different de l'original quand c'est possible.</summary>
    public static List<T> ShuffledDifferent<T>(IList<T> source) where T : notnull
    {
        if (source.Count < 2 || source.Distinct().Count() < 2)
            return source.ToList();
        for (var attempt = 0; attempt < 20; attempt++)
        {
            var list = Shuffled(source);
            if (!list.SequenceEqual(source))
                return list;
        }
        var fallback = source.ToList();
        (fallback[0], fallback[^1]) = (fallback[^1], fallback[0]);
        return fallback;
    }
}
