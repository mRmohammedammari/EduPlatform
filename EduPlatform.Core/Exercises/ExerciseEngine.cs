using System.Text.Json;
using System.Text.RegularExpressions;

namespace EduPlatform.Core.Exercises;

/// <summary>Types of question a course test can contain.</summary>
public static class QuestionTypes
{
    public const string SingleChoice = "SingleChoice";
    public const string Matching = "Matching";
    public const string Ordering = "Ordering";
    public const string FillBlanks = "FillBlanks";

    public static readonly string[] All = { SingleChoice, Matching, Ordering, FillBlanks };

    /// <summary>Exercises answered by dragging items (everything except the plain QCM).</summary>
    public static bool IsInteractive(string? type) =>
        type is Matching or Ordering or FillBlanks;

    /// <summary>Returns the canonical spelling of a type, or null when it is unknown.</summary>
    public static string? Canonical(string? type) =>
        string.IsNullOrWhiteSpace(type)
            ? SingleChoice
            : All.FirstOrDefault(known => string.Equals(known, type.Trim(), StringComparison.OrdinalIgnoreCase));
}

public sealed class MatchingPair
{
    public string Left { get; set; } = string.Empty;
    public string Right { get; set; } = string.Empty;
}

/// <summary>Associate each term on the left with the right definition.</summary>
public sealed class MatchingConfig
{
    public List<MatchingPair> Pairs { get; set; } = new();
}

/// <summary>Put the items back in order. <see cref="Items"/> is the CORRECT order.</summary>
public sealed class OrderingConfig
{
    public List<string> Items { get; set; } = new();
}

/// <summary>
/// Text with blanks marked {{1}}, {{2}}... to fill with words dragged from a word bank.
/// <see cref="Answers"/>[i] is the right word for blank i + 1; <see cref="Distractors"/> are wrong words.
/// </summary>
public sealed class FillBlanksConfig
{
    public string Text { get; set; } = string.Empty;
    public List<string> Answers { get; set; } = new();
    public List<string> Distractors { get; set; } = new();
}

public sealed record ExerciseValidation(bool Ok, string? Error, string Config)
{
    public static ExerciseValidation Fail(string error) => new(false, error, string.Empty);
    public static ExerciseValidation Success(string config) => new(true, null, config);
}

/// <summary>Result of grading one answer. Earned is proportional to the correct parts (partial credit).</summary>
public sealed record ExerciseGrade(decimal Earned, bool IsCorrect, int CorrectParts, int TotalParts);

/// <summary>
/// Validation, student view and grading of the interactive exercises. Pure functions: the server is
/// the only place where the solution is known, and it never sends it before the test is submitted.
/// </summary>
public static class ExerciseEngine
{
    public const int MaxConfigLength = 6000;
    public const int MaxAnswerLength = 4000;
    public const int MinItems = 2;
    public const int MaxItems = 8;
    public const int MaxBlanks = 6;
    public const int MaxDistractors = 6;
    public const int MaxLabelLength = 120;
    public const int MaxTextLength = 800;

    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        WriteIndented = false,
    };

    private static readonly Regex BlankMarker = new(@"\{\{(\d+)\}\}", RegexOptions.Compiled);

    // ------------------------------------------------------------------ validation
    /// <summary>Checks an exercise description and returns it cleaned (trimmed, normalized JSON).</summary>
    public static ExerciseValidation Validate(string type, string? configJson)
    {
        if (string.IsNullOrWhiteSpace(configJson))
            return ExerciseValidation.Fail("La description de l'exercice est vide.");
        if (configJson.Length > MaxConfigLength)
            return ExerciseValidation.Fail("La description de l'exercice est trop longue.");

        try
        {
            return type switch
            {
                QuestionTypes.Matching => ValidateMatching(configJson),
                QuestionTypes.Ordering => ValidateOrdering(configJson),
                QuestionTypes.FillBlanks => ValidateFillBlanks(configJson),
                _ => ExerciseValidation.Fail("Type d'exercice inconnu."),
            };
        }
        catch (JsonException)
        {
            return ExerciseValidation.Fail("La description de l'exercice est invalide.");
        }
    }

    private static string? CheckLabel(string? value, string what)
    {
        if (string.IsNullOrWhiteSpace(value))
            return $"{what} ne peut pas être vide.";
        if (value.Trim().Length > MaxLabelLength)
            return $"{what} est trop long ({MaxLabelLength} caractères maximum).";
        return null;
    }

    private static ExerciseValidation ValidateMatching(string json)
    {
        var config = JsonSerializer.Deserialize<MatchingConfig>(json, Json) ?? new MatchingConfig();
        if (config.Pairs.Count < MinItems || config.Pairs.Count > MaxItems)
            return ExerciseValidation.Fail($"Un exercice d'association contient de {MinItems} à {MaxItems} paires.");

        var cleaned = new MatchingConfig();
        foreach (var pair in config.Pairs)
        {
            var error = CheckLabel(pair?.Left, "Un terme") ?? CheckLabel(pair?.Right, "Une réponse associée");
            if (error != null)
                return ExerciseValidation.Fail(error);
            cleaned.Pairs.Add(new MatchingPair { Left = pair!.Left.Trim(), Right = pair.Right.Trim() });
        }

        if (HasDuplicates(cleaned.Pairs.Select(pair => pair.Left)))
            return ExerciseValidation.Fail("Deux termes sont identiques : chaque terme doit être unique.");
        if (HasDuplicates(cleaned.Pairs.Select(pair => pair.Right)))
            return ExerciseValidation.Fail("Deux réponses associées sont identiques : chaque réponse doit être unique.");

        return ExerciseValidation.Success(JsonSerializer.Serialize(cleaned, Json));
    }

    private static ExerciseValidation ValidateOrdering(string json)
    {
        var config = JsonSerializer.Deserialize<OrderingConfig>(json, Json) ?? new OrderingConfig();
        if (config.Items.Count < MinItems || config.Items.Count > MaxItems)
            return ExerciseValidation.Fail($"Un exercice d'ordre contient de {MinItems} à {MaxItems} éléments.");

        var cleaned = new OrderingConfig();
        foreach (var item in config.Items)
        {
            var error = CheckLabel(item, "Un élément");
            if (error != null)
                return ExerciseValidation.Fail(error);
            cleaned.Items.Add(item.Trim());
        }

        if (HasDuplicates(cleaned.Items))
            return ExerciseValidation.Fail("Deux éléments sont identiques : chaque élément doit être unique.");

        return ExerciseValidation.Success(JsonSerializer.Serialize(cleaned, Json));
    }

    private static ExerciseValidation ValidateFillBlanks(string json)
    {
        var config = JsonSerializer.Deserialize<FillBlanksConfig>(json, Json) ?? new FillBlanksConfig();
        var text = (config.Text ?? string.Empty).Trim();
        if (text.Length == 0)
            return ExerciseValidation.Fail("Le texte à trous est vide.");
        if (text.Length > MaxTextLength)
            return ExerciseValidation.Fail($"Le texte est trop long ({MaxTextLength} caractères maximum).");

        var numbers = BlankMarker.Matches(text).Select(match => int.Parse(match.Groups[1].Value)).ToList();
        if (numbers.Count == 0)
            return ExerciseValidation.Fail("Le texte doit contenir au moins un trou.");
        if (numbers.Count > MaxBlanks)
            return ExerciseValidation.Fail($"Le texte contient trop de trous ({MaxBlanks} maximum).");
        if (!numbers.SequenceEqual(Enumerable.Range(1, numbers.Count)))
            return ExerciseValidation.Fail("Les trous doivent être numérotés dans l'ordre : {{1}}, {{2}}, ...");

        if (config.Answers.Count != numbers.Count)
            return ExerciseValidation.Fail("Il faut exactement un mot correct par trou.");

        var answers = new List<string>();
        foreach (var answer in config.Answers)
        {
            var error = CheckLabel(answer, "Un mot");
            if (error != null)
                return ExerciseValidation.Fail(error);
            answers.Add(answer.Trim());
        }

        var distractors = new List<string>();
        foreach (var distractor in config.Distractors ?? new List<string>())
        {
            if (string.IsNullOrWhiteSpace(distractor))
                continue;
            var error = CheckLabel(distractor, "Un mot en trop");
            if (error != null)
                return ExerciseValidation.Fail(error);
            distractors.Add(distractor.Trim());
        }

        if (distractors.Count > MaxDistractors)
            return ExerciseValidation.Fail($"Trop de mots en trop ({MaxDistractors} maximum).");
        if (distractors.Any(word => answers.Contains(word, StringComparer.OrdinalIgnoreCase)))
            return ExerciseValidation.Fail("Un mot en trop est identique à une bonne réponse.");

        var cleaned = new FillBlanksConfig { Text = text, Answers = answers, Distractors = distractors };
        return ExerciseValidation.Success(JsonSerializer.Serialize(cleaned, Json));
    }

    private static bool HasDuplicates(IEnumerable<string> values) =>
        values.GroupBy(value => value.Trim(), StringComparer.OrdinalIgnoreCase).Any(group => group.Count() > 1);

    // ------------------------------------------------------------------ student view
    /// <summary>
    /// What the learner receives: the material to work with, shuffled, WITHOUT the solution.
    /// Returns an object that serializes to JSON (camelCase).
    /// </summary>
    public static object BuildStudentConfig(string type, string? configJson, Random? random = null)
    {
        random ??= Random.Shared;
        if (string.IsNullOrWhiteSpace(configJson))
            return new { };

        switch (type)
        {
            case QuestionTypes.Matching:
            {
                var config = JsonSerializer.Deserialize<MatchingConfig>(configJson, Json) ?? new MatchingConfig();
                var lefts = config.Pairs.Select(pair => pair.Left).ToList();
                var rights = Shuffle(config.Pairs.Select(pair => pair.Right).ToList(), random, keepOrder: false);
                return new { lefts, rights };
            }
            case QuestionTypes.Ordering:
            {
                var config = JsonSerializer.Deserialize<OrderingConfig>(configJson, Json) ?? new OrderingConfig();
                return new { items = Shuffle(config.Items, random, keepOrder: false) };
            }
            case QuestionTypes.FillBlanks:
            {
                var config = JsonSerializer.Deserialize<FillBlanksConfig>(configJson, Json) ?? new FillBlanksConfig();
                var bank = Shuffle(config.Answers.Concat(config.Distractors).ToList(), random, keepOrder: false);
                return new { text = config.Text, blankCount = config.Answers.Count, wordBank = bank };
            }
            default:
                return new { };
        }
    }

    /// <summary>Full description (with the solution) for the review shown after submission.</summary>
    public static JsonElement Solution(string? configJson) =>
        string.IsNullOrWhiteSpace(configJson)
            ? JsonSerializer.SerializeToElement(new { })
            : JsonSerializer.Deserialize<JsonElement>(configJson, Json);

    /// <summary>Fisher-Yates shuffle. When possible the result differs from the input order.</summary>
    public static List<string> Shuffle(IList<string> source, Random random, bool keepOrder)
    {
        var list = source.ToList();
        if (keepOrder || list.Count < 2)
            return list;

        for (var attempt = 0; attempt < 12; attempt++)
        {
            for (var i = list.Count - 1; i > 0; i--)
            {
                var j = random.Next(i + 1);
                (list[i], list[j]) = (list[j], list[i]);
            }

            if (!list.SequenceEqual(source) || source.Distinct().Count() < 2)
                break;
        }

        return list;
    }

    // ------------------------------------------------------------------ grading
    /// <summary>Grades an answer. The answer is a JSON string (object, array, array) sent by the client.</summary>
    public static ExerciseGrade Grade(string type, string? configJson, string? answerJson, int points)
    {
        var correct = 0;
        var total = 0;

        try
        {
            if (!string.IsNullOrWhiteSpace(configJson))
            {
                var hasAnswer = !string.IsNullOrWhiteSpace(answerJson) && answerJson.Length <= MaxAnswerLength;
                switch (type)
                {
                    case QuestionTypes.Matching:
                    {
                        var config = JsonSerializer.Deserialize<MatchingConfig>(configJson, Json) ?? new MatchingConfig();
                        total = config.Pairs.Count;
                        var given = hasAnswer
                            ? JsonSerializer.Deserialize<Dictionary<string, string?>>(answerJson!, Json)
                            : null;
                        if (given != null)
                        {
                            var byLeft = given.ToDictionary(pair => pair.Key.Trim(), pair => pair.Value?.Trim(), StringComparer.OrdinalIgnoreCase);
                            correct = config.Pairs.Count(pair =>
                                byLeft.TryGetValue(pair.Left.Trim(), out var right) &&
                                string.Equals(right, pair.Right.Trim(), StringComparison.OrdinalIgnoreCase));
                        }
                        break;
                    }
                    case QuestionTypes.Ordering:
                    {
                        var config = JsonSerializer.Deserialize<OrderingConfig>(configJson, Json) ?? new OrderingConfig();
                        total = config.Items.Count;
                        var given = hasAnswer ? JsonSerializer.Deserialize<List<string?>>(answerJson!, Json) : null;
                        if (given != null)
                            for (var i = 0; i < config.Items.Count && i < given.Count; i++)
                                if (string.Equals(given[i]?.Trim(), config.Items[i].Trim(), StringComparison.OrdinalIgnoreCase))
                                    correct++;
                        break;
                    }
                    case QuestionTypes.FillBlanks:
                    {
                        var config = JsonSerializer.Deserialize<FillBlanksConfig>(configJson, Json) ?? new FillBlanksConfig();
                        total = config.Answers.Count;
                        var given = hasAnswer ? JsonSerializer.Deserialize<List<string?>>(answerJson!, Json) : null;
                        if (given != null)
                            for (var i = 0; i < config.Answers.Count && i < given.Count; i++)
                                if (string.Equals(given[i]?.Trim(), config.Answers[i].Trim(), StringComparison.OrdinalIgnoreCase))
                                    correct++;
                        break;
                    }
                }
            }
        }
        catch (JsonException)
        {
            correct = 0; // malformed answer: no credit, never an error
        }

        var earned = total == 0 ? 0m : Math.Round(points * (decimal)correct / total, 2);
        return new ExerciseGrade(earned, total > 0 && correct == total, correct, total);
    }
}
