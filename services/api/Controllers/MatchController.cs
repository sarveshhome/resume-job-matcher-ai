using System.Net.Http.Json;
using Microsoft.AspNetCore.Mvc;

namespace ResumeMatcher.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public class MatchController(IHttpClientFactory httpClientFactory) : ControllerBase
{
    [HttpPost]
    public async Task<IActionResult> Create([FromBody] MatchRequest request, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(request.ResumeText) || request.ResumeText.Length < 20)
            return BadRequest(new { error = "Resume text must contain at least 20 characters." });
        if (string.IsNullOrWhiteSpace(request.JobDescription) || request.JobDescription.Length < 20)
            return BadRequest(new { error = "Job description must contain at least 20 characters." });

        var client = httpClientFactory.CreateClient("AiService");
        try
        {
            var response = await client.PostAsJsonAsync("match", request, cancellationToken);
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            return new ContentResult
            {
                StatusCode = (int)response.StatusCode,
                Content = body,
                ContentType = "application/json"
            };
        }
        catch (HttpRequestException)
        {
            return StatusCode(503, new { error = "AI service is currently unavailable." });
        }
        catch (TaskCanceledException)
        {
            return StatusCode(504, new { error = "AI service request timed out." });
        }
    }
}

public record MatchRequest(string ResumeText, string JobDescription);
