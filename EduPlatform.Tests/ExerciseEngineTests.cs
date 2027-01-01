using System.Text.Json;
using EduPlatform.Core.Exercises;
using Xunit;

namespace EduPlatform.Tests;

public class ExerciseEngineTests
{
    private const string Matching = """{"pairs":[{"left":"Dog","right":"Chien"},{"left":"Cat","right":"Chat"},{"left":"Bird","right":"Oiseau"}]}""";
    private const string Ordering = """{"items":["Analyser","Concevoir","Coder","Tester"]}""";
    private const string Blanks = """{"text":"Le {{1}} mange une {{2}}.","answers":["chat","souris"],"distractors":["chien"]}""";

    [Fact]
    public void Validate_AcceptsWellFormedExercises()
    {
        Assert.True(ExerciseEngine.Validate(QuestionTypes.Matching, Matching).Ok);
        Assert.True(ExerciseEngine.Validate(QuestionTypes.Ordering, Ordering).Ok);
        Assert.True(ExerciseEngine.Validate(QuestionTypes.FillBlanks, Blanks).Ok);
    }

    [Theory]
    [InlineData("Matching", """{"pairs":[{"left":"A","right":"1"}]}""")]
    [InlineData("Matching", """{"pairs":[{"left":"A","right":"1"},{"left":"a","right":"2"}]}""")]
    [InlineData("Matching", """{"pairs":[{"left":"A","right":""},{"left":"B","right":"2"}]}""")]
    [InlineData("Ordering", """{"items":["Seul"]}""")]
    [InlineData("Ordering", """{"items":["X","x"]}""")]
    [InlineData("FillBlanks", """{"text":"Pas de trou","answers":[],"distractors":[]}""")]
    [InlineData("FillBlanks", """{"text":"{{2}} puis {{1}}","answers":["a","b"]}""")]
    [InlineData("FillBlanks", """{"text":"{{1}}","answers":["a","b"]}""")]
    [InlineData("FillBlanks", """{"text":"{{1}}","answers":["a"],"distractors":["A"]}""")]
    [InlineData("Matching", "pas du json")]
    [InlineData("Unknown", "{}")]
    public void Validate_RejectsInvalidExercises(string type, string config)
    {
        var result = ExerciseEngine.Validate(type, config);
        Assert.False(result.Ok);
        Assert.False(string.IsNullOrEmpty(result.Error));
    }

    [Fact]
    public void Validate_TrimsAndNormalizes()
    {
        var result = ExerciseEngine.Validate(QuestionTypes.Ordering, """{"items":["  un ","deux"]}""");
        Assert.True(result.Ok);
        Assert.Contains("\"un\"", result.Config);
    }

    [Fact]
    public void StudentView_NeverLeaksTheSolution()
    {
        var matching = JsonSerializer.Serialize(ExerciseEngine.BuildStudentConfig(QuestionTypes.Matching, Matching));
        Assert.DoesNotContain("pairs", matching);
        Assert.Contains("Chien", matching);

        var blanks = JsonSerializer.Serialize(ExerciseEngine.BuildStudentConfig(QuestionTypes.FillBlanks, Blanks));
        Assert.DoesNotContain("answers", blanks);
        Assert.Contains("\"blankCount\":2", blanks);
        Assert.Contains("chien", blanks); // distractor is in the word bank
    }

    [Fact]
    public void StudentView_OrderingIsShuffledDifferently()
    {
        for (var seed = 0; seed < 30; seed++)
        {
            var view = JsonSerializer.SerializeToElement(
                ExerciseEngine.BuildStudentConfig(QuestionTypes.Ordering, Ordering, new Random(seed)));
            var items = view.GetProperty("items").EnumerateArray().Select(e => e.GetString()).ToList();
            Assert.Equal(4, items.Count);
            Assert.NotEqual(new[] { "Analyser", "Concevoir", "Coder", "Tester" }, items);
        }
    }

    [Fact]
    public void Grade_Matching_GivesPartialCredit()
    {
        var all = ExerciseEngine.Grade(QuestionTypes.Matching, Matching,
            """{"Dog":"Chien","Cat":"Chat","Bird":"Oiseau"}""", 6);
        Assert.True(all.IsCorrect);
        Assert.Equal(6m, all.Earned);

        var partial = ExerciseEngine.Grade(QuestionTypes.Matching, Matching,
            """{"Dog":"Chien","Cat":"Oiseau","Bird":"Chat"}""", 6);
        Assert.False(partial.IsCorrect);
        Assert.Equal(2m, partial.Earned);
    }

    [Fact]
    public void Grade_Ordering_CountsItemsInRightPlace()
    {
        var perfect = ExerciseEngine.Grade(QuestionTypes.Ordering, Ordering,
            """["Analyser","Concevoir","Coder","Tester"]""", 4);
        Assert.True(perfect.IsCorrect);

        var swapped = ExerciseEngine.Grade(QuestionTypes.Ordering, Ordering,
            """["Analyser","Concevoir","Tester","Coder"]""", 4);
        Assert.False(swapped.IsCorrect);
        Assert.Equal(2m, swapped.Earned);
    }

    [Fact]
    public void Grade_FillBlanks_IsCaseInsensitiveAndPerBlank()
    {
        var ok = ExerciseEngine.Grade(QuestionTypes.FillBlanks, Blanks, """["Chat","souris"]""", 2);
        Assert.True(ok.IsCorrect);

        var half = ExerciseEngine.Grade(QuestionTypes.FillBlanks, Blanks, """["chien","souris"]""", 2);
        Assert.Equal(1m, half.Earned);
        Assert.Equal(1, half.CorrectParts);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("pas du json")]
    [InlineData("{\"a\":1}")]
    [InlineData("[]")]
    public void Grade_MissingOrMalformedAnswer_ScoresZeroWithoutThrowing(string? answer)
    {
        foreach (var (type, config) in new[]
                 { (QuestionTypes.Matching, Matching), (QuestionTypes.Ordering, Ordering), (QuestionTypes.FillBlanks, Blanks) })
        {
            var grade = ExerciseEngine.Grade(type, config, answer, 3);
            Assert.Equal(0m, grade.Earned);
            Assert.False(grade.IsCorrect);
        }
    }

    [Fact]
    public void Grade_OversizedAnswer_ScoresZero()
    {
        var huge = "[\"" + new string('x', ExerciseEngine.MaxAnswerLength + 10) + "\"]";
        Assert.Equal(0m, ExerciseEngine.Grade(QuestionTypes.Ordering, Ordering, huge, 2).Earned);
    }

    [Fact]
    public void Canonical_HandlesDefaultsAndCase()
    {
        Assert.Equal(QuestionTypes.SingleChoice, QuestionTypes.Canonical(null));
        Assert.Equal(QuestionTypes.Matching, QuestionTypes.Canonical("matching"));
        Assert.Null(QuestionTypes.Canonical("nope"));
    }
}
