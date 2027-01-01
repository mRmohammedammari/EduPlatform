using System.Text.Json;
using EduPlatform.Core.Exercises;

namespace EduPlatform.Core.Activities;

/// <summary>Cles des modeles d'activites disponibles.</summary>
public static class ActivityTemplates
{
    public const string Quiz = "quiz";
    public const string TvQuiz = "tv-quiz";
    public const string Wheel = "wheel";
    public const string OpenBox = "open-box";
    public const string Anagram = "anagram";
    public const string Unjumble = "unjumble";
    public const string GroupSort = "group-sort";
    public const string MatchUp = "match-up";
    public const string FlashCards = "flash-cards";
    public const string RandomCards = "random-cards";
    public const string CompleteSentence = "complete-sentence";
    public const string FindMatch = "find-match";

    public static readonly string[] All =
    {
        Quiz, TvQuiz, Wheel, OpenBox, Anagram, Unjumble,
        GroupSort, MatchUp, FlashCards, RandomCards, CompleteSentence, FindMatch
    };

    public static bool IsValid(string? template) => template != null && Array.IndexOf(All, template) >= 0;
}

public record ActivityValidation(bool Ok, string Error, string Content)
{
    public static ActivityValidation Fail(string error) => new(false, error, "{}");
    public static ActivityValidation Success(string content) => new(true, string.Empty, content);
}

/// <summary>
/// Valide et normalise le contenu JSON d'une activite selon son modele. Le contenu renvoye est
/// reconstruit champ par champ : rien de ce qui n'est pas attendu n'est conserve.
/// </summary>
public static class ActivityContentValidator
{
    public const int MaxContentLength = 60_000;
    public const int MaxLabel = 200;
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase };

    private sealed class Bad : Exception { public Bad(string message) : base(message) { } }

    public static ActivityValidation Validate(string? template, string? content)
    {
        if (!ActivityTemplates.IsValid(template))
            return ActivityValidation.Fail("Modèle d'activité inconnu.");
        if (string.IsNullOrWhiteSpace(content))
            return ActivityValidation.Fail("Le contenu de l'activité est obligatoire.");
        if (content.Length > MaxContentLength)
            return ActivityValidation.Fail("Le contenu de l'activité est trop volumineux.");

        try
        {
            using var doc = JsonDocument.Parse(content);
            var root = doc.RootElement;
            if (root.ValueKind != JsonValueKind.Object)
                return ActivityValidation.Fail("Le contenu de l'activité est invalide.");

            object cleaned = template switch
            {
                ActivityTemplates.Quiz or ActivityTemplates.TvQuiz => new { questions = Questions(root, 1, 50, required: true) },
                ActivityTemplates.Wheel => Wheel(root),
                ActivityTemplates.OpenBox => new { items = Items(root, 3, 50, 1, MaxLabel, "éléments") },
                ActivityTemplates.RandomCards => new { items = Items(root, 2, 50, 1, MaxLabel, "cartes") },
                ActivityTemplates.Anagram => new { items = Items(root, 1, 30, 2, 40, "mots", "Chaque mot ou expression doit avoir au moins 2 caractères (40 au plus).") },
                ActivityTemplates.Unjumble => new { items = Sentences(root) },
                ActivityTemplates.GroupSort => new { groups = Groups(root) },
                ActivityTemplates.MatchUp or ActivityTemplates.FlashCards or ActivityTemplates.FindMatch
                    => new { pairs = Pairs(root, template) },
                _ => CompleteSentence(content)
            };
            return ActivityValidation.Success(JsonSerializer.Serialize(cleaned, Json));
        }
        catch (Bad ex)
        {
            return ActivityValidation.Fail(ex.Message);
        }
        catch (JsonException)
        {
            return ActivityValidation.Fail("Le contenu de l'activité est invalide.");
        }
    }

    private static string Text(JsonElement element, string name, int max, bool required = true)
    {
        var value = element.ValueKind == JsonValueKind.Object && element.TryGetProperty(name, out var p) && p.ValueKind == JsonValueKind.String
            ? (p.GetString() ?? string.Empty).Trim()
            : string.Empty;
        if (required && value.Length == 0)
            throw new Bad("Un champ obligatoire est vide.");
        if (value.Length > max)
            throw new Bad($"Un texte dépasse {max} caractères.");
        return value;
    }

    private static JsonElement Array(JsonElement root, string name)
    {
        if (!root.TryGetProperty(name, out var array) || array.ValueKind != JsonValueKind.Array)
            throw new Bad("Le contenu de l'activité est incomplet.");
        return array;
    }

    private static List<string> Items(JsonElement root, int min, int max, int minLen, int maxLen, string what, string? lenMessage = null)
    {
        var result = new List<string>();
        foreach (var item in Array(root, "items").EnumerateArray())
        {
            var text = item.ValueKind == JsonValueKind.String ? (item.GetString() ?? string.Empty).Trim() : string.Empty;
            if (text.Length == 0) continue;
            if (text.Length < minLen || text.Length > maxLen)
                throw new Bad(lenMessage ?? $"Chaque élément doit faire entre {minLen} et {maxLen} caractères.");
            result.Add(text);
        }
        if (result.Count < min || result.Count > max)
            throw new Bad($"Indiquez entre {min} et {max} {what}.");
        return result;
    }

    private static List<string> Sentences(JsonElement root)
    {
        var items = Items(root, 1, 30, 3, 200, "phrases");
        if (items.Any(s => s.Split(' ', StringSplitOptions.RemoveEmptyEntries).Length < 2))
            throw new Bad("Chaque phrase doit contenir au moins 2 mots.");
        return items;
    }

    private static object Wheel(JsonElement root)
    {
        var mode = root.TryGetProperty("mode", out var m) && m.ValueKind == JsonValueKind.String ? m.GetString() : "simple";
        if (mode == "questions")
            return new { mode = "questions", questions = Questions(root, 3, 50, required: false) };
        return new { mode = "simple", items = Items(root, 3, 50, 1, MaxLabel, "éléments") };
    }

    private static List<object> Questions(JsonElement root, int min, int max, bool required)
    {
        var result = new List<object>();
        foreach (var q in Array(root, "questions").EnumerateArray())
        {
            var text = Text(q, "text", 500);
            var answers = new List<object>();
            var correct = 0;
            if (q.TryGetProperty("answers", out var list) && list.ValueKind == JsonValueKind.Array)
            {
                foreach (var a in list.EnumerateArray())
                {
                    var answer = Text(a, "text", MaxLabel, required: false);
                    if (answer.Length == 0) continue;
                    var ok = a.TryGetProperty("correct", out var c) && c.ValueKind == JsonValueKind.True;
                    if (ok) correct++;
                    answers.Add(new { text = answer, correct = ok });
                }
            }
            if (required)
            {
                if (answers.Count < 2 || answers.Count > 6)
                    throw new Bad("Chaque question doit avoir entre 2 et 6 réponses.");
                if (correct != 1)
                    throw new Bad("Chaque question doit avoir exactement une bonne réponse.");
            }
            else if (answers.Count > 0 && (answers.Count < 2 || correct < 1))
            {
                throw new Bad("Une question avec réponses doit en avoir au moins 2, dont une bonne.");
            }
            result.Add(new { text, answers });
        }
        if (result.Count < min || result.Count > max)
            throw new Bad($"Indiquez entre {min} et {max} questions.");
        return result;
    }

    private static List<object> Pairs(JsonElement root, string template)
    {
        var result = new List<object>();
        var rights = new List<string>();
        foreach (var p in Array(root, "pairs").EnumerateArray())
        {
            var left = Text(p, "left", MaxLabel, required: false);
            var right = Text(p, "right", 300, required: false);
            if (left.Length == 0 && right.Length == 0) continue;
            if (left.Length == 0 || right.Length == 0)
                throw new Bad("Chaque paire doit avoir les deux côtés renseignés.");
            result.Add(new { left, right });
            rights.Add(right.ToLowerInvariant());
        }
        var max = template == ActivityTemplates.FlashCards ? 50 : 30;
        if (result.Count < 2 || result.Count > max)
            throw new Bad($"Indiquez entre 2 et {max} paires.");
        if (template != ActivityTemplates.FlashCards && rights.Distinct().Count() != rights.Count)
            throw new Bad("Les réponses doivent toutes être différentes.");
        return result;
    }

    private static List<object> Groups(JsonElement root)
    {
        var result = new List<object>();
        var names = new List<string>();
        var total = 0;
        foreach (var g in Array(root, "groups").EnumerateArray())
        {
            var name = Text(g, "name", 60);
            var items = Items(g, 1, 15, 1, MaxLabel, "éléments par groupe");
            total += items.Count;
            result.Add(new { name, items });
            names.Add(name.ToLowerInvariant());
        }
        if (result.Count < 2 || result.Count > 4)
            throw new Bad("Indiquez entre 2 et 4 groupes.");
        if (names.Distinct().Count() != names.Count)
            throw new Bad("Les groupes doivent avoir des noms différents.");
        if (total > 40)
            throw new Bad("40 éléments au maximum au total.");
        return result;
    }

    private static object CompleteSentence(string content)
    {
        var validation = ExerciseEngine.Validate(QuestionTypes.FillBlanks, content);
        if (!validation.Ok)
            throw new Bad(validation.Error ?? "Texte à trous invalide.");
        return JsonSerializer.Deserialize<JsonElement>(validation.Config);
    }
}
