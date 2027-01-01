using System.Text.Json;
using EduPlatform.Core.Activities;
using Xunit;

namespace EduPlatform.Tests;

public class ActivityContentValidatorTests
{
    private static string Q(int correct = 1, int answers = 3)
    {
        var list = string.Join(",", Enumerable.Range(0, answers).Select(i => $"{{\"text\":\"r{i}\",\"correct\":{(i < correct ? "true" : "false")}}}"));
        return $"{{\"questions\":[{{\"text\":\"Question ?\",\"answers\":[{list}]}}]}}";
    }

    [Theory]
    [InlineData("quiz")]
    [InlineData("tv-quiz")]
    public void Quiz_is_valid_with_one_correct_answer(string template)
        => Assert.True(ActivityContentValidator.Validate(template, Q()).Ok);

    [Theory]
    [InlineData(0, 3)]
    [InlineData(2, 3)]
    [InlineData(1, 1)]
    [InlineData(1, 7)]
    public void Quiz_rejects_bad_answer_sets(int correct, int answers)
        => Assert.False(ActivityContentValidator.Validate("quiz", Q(correct, answers)).Ok);

    [Fact]
    public void Unknown_template_is_rejected()
        => Assert.False(ActivityContentValidator.Validate("nope", "{}").Ok);

    [Theory]
    [InlineData("")]
    [InlineData("pas du json")]
    [InlineData("[1,2]")]
    public void Malformed_content_is_rejected(string content)
        => Assert.False(ActivityContentValidator.Validate("quiz", content).Ok);

    [Fact]
    public void Oversized_content_is_rejected()
        => Assert.False(ActivityContentValidator.Validate("open-box", new string('x', ActivityContentValidator.MaxContentLength + 1)).Ok);

    [Theory]
    [InlineData("open-box", "{\"items\":[\"a\",\"b\",\"c\"]}", true)]
    [InlineData("open-box", "{\"items\":[\"a\",\"b\"]}", false)]
    [InlineData("random-cards", "{\"items\":[\"a\",\"b\"]}", true)]
    [InlineData("random-cards", "{\"items\":[\"a\"]}", false)]
    [InlineData("anagram", "{\"items\":[\"chat\"]}", true)]
    [InlineData("anagram", "{\"items\":[\"a\"]}", false)]
    [InlineData("unjumble", "{\"items\":[\"Je mange une pomme\"]}", true)]
    [InlineData("unjumble", "{\"items\":[\"Bonjour\"]}", false)]
    [InlineData("wheel", "{\"mode\":\"simple\",\"items\":[\"a\",\"b\",\"c\"]}", true)]
    [InlineData("wheel", "{\"items\":[\"a\",\"b\"]}", false)]
    public void List_templates(string template, string content, bool ok)
        => Assert.Equal(ok, ActivityContentValidator.Validate(template, content).Ok);

    [Fact]
    public void Wheel_with_questions_allows_free_questions()
    {
        var content = "{\"mode\":\"questions\",\"questions\":[{\"text\":\"a\"},{\"text\":\"b\"},{\"text\":\"c\",\"answers\":[{\"text\":\"x\",\"correct\":true},{\"text\":\"y\"}]}]}";
        Assert.True(ActivityContentValidator.Validate("wheel", content).Ok);
    }

    [Theory]
    [InlineData("match-up")]
    [InlineData("flash-cards")]
    [InlineData("find-match")]
    public void Pair_templates(string template)
    {
        Assert.True(ActivityContentValidator.Validate(template, "{\"pairs\":[{\"left\":\"a\",\"right\":\"1\"},{\"left\":\"b\",\"right\":\"2\"}]}").Ok);
        Assert.False(ActivityContentValidator.Validate(template, "{\"pairs\":[{\"left\":\"a\",\"right\":\"1\"}]}").Ok);
        Assert.False(ActivityContentValidator.Validate(template, "{\"pairs\":[{\"left\":\"a\",\"right\":\"1\"},{\"left\":\"b\"}]}").Ok);
    }

    [Fact]
    public void Match_up_needs_distinct_answers_but_flash_cards_do_not()
    {
        const string same = "{\"pairs\":[{\"left\":\"a\",\"right\":\"1\"},{\"left\":\"b\",\"right\":\"1\"}]}";
        Assert.False(ActivityContentValidator.Validate("match-up", same).Ok);
        Assert.True(ActivityContentValidator.Validate("flash-cards", same).Ok);
    }

    [Fact]
    public void Group_sort_rules()
    {
        Assert.True(ActivityContentValidator.Validate("group-sort", "{\"groups\":[{\"name\":\"A\",\"items\":[\"1\"]},{\"name\":\"B\",\"items\":[\"2\",\"3\"]}]}").Ok);
        Assert.False(ActivityContentValidator.Validate("group-sort", "{\"groups\":[{\"name\":\"A\",\"items\":[\"1\"]}]}").Ok);
        Assert.False(ActivityContentValidator.Validate("group-sort", "{\"groups\":[{\"name\":\"A\",\"items\":[\"1\"]},{\"name\":\"a\",\"items\":[\"2\"]}]}").Ok);
    }

    [Fact]
    public void Complete_sentence_reuses_the_fill_blanks_rules()
    {
        Assert.True(ActivityContentValidator.Validate("complete-sentence", "{\"text\":\"Le {{1}} mange.\",\"answers\":[\"chat\"],\"distractors\":[\"chien\"]}").Ok);
        Assert.False(ActivityContentValidator.Validate("complete-sentence", "{\"text\":\"Sans trou.\",\"answers\":[]}").Ok);
    }

    [Fact]
    public void Unexpected_fields_and_html_are_dropped_or_kept_as_inert_text()
    {
        var result = ActivityContentValidator.Validate("open-box", "{\"items\":[\"<b>a</b>\",\"b\",\"c\"],\"evil\":\"x\"}");
        Assert.True(result.Ok);
        using var doc = JsonDocument.Parse(result.Content);
        Assert.False(doc.RootElement.TryGetProperty("evil", out _));
    }
}
