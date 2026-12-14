# PodcastDataAPI Ruby library

The official client for [PodcastDataAPI](https://podcastdataapi.com): podcast and episode metadata from publishers' RSS feeds, transcripts, and full-text search. API documentation: [podcastdataapi.com/documentation](https://podcastdataapi.com/documentation).

## Requirements

Ruby 3.0 or newer. No dependencies outside the Ruby standard library.

## Install

```sh
gem install cambrixapi-podcast-data
```

or in your Gemfile:

```ruby
gem "cambrixapi-podcast-data"
```

## Usage

```ruby
require "cambrixapi/podcast_data"

client = CambrixAPI::PodcastData::Client.new(api_key: ENV["PODCASTDATA_API_KEY"])

results = client.search(q: "gardening", type: "podcast", language: ["en"], limit: 5)
results.data.each { |result| puts "#{result[:id]} #{result[:title]}" }

first = results.data.first
podcast = client.podcasts.get(first[:id]) if first

client.podcasts.list_episodes(podcast[:id], limit: 100).each do |episode|
  puts "#{episode[:published_at]} #{episode[:title]}"
end
```

Get a key at [podcastdataapi.com](https://podcastdataapi.com).

## Example

[`examples/`](https://github.com/cambrixapi/podcast-data-ruby/tree/main/examples) has a complete program that finds an episode with transcript text, then prints its podcast, the podcast's latest episodes and the start of the transcript, with the steps to run it.

## Configuration

```ruby
client = CambrixAPI::PodcastData::Client.new(
  api_key: "your key",   # default: the PODCASTDATA_API_KEY environment variable
  base_url: "https://api.podcastdataapi.com",
  timeout: 20,           # seconds per attempt, default 60
  max_retries: 5,        # default 2
)
```

A missing key raises `ArgumentError`. Requests go through `Net::HTTP`, which uses the proxy in the `http_proxy` environment variable for every request, including HTTPS (it does not read `HTTPS_PROXY`), and honours `no_proxy`. There is no option to plug in another HTTP client or a logging hook. Create one client and reuse it; it is safe to share between threads.

## Methods

| Method | Endpoint | Returns | Description |
|---|---|---|---|
| `client.podcasts.lookup` | `GET /v1/podcasts/lookup` | `{ data:, meta: }` | Find a podcast by feed URL, podcast GUID, Apple Podcasts id or feed id |
| `client.episodes.lookup` | `GET /v1/episodes/lookup` | `{ data:, meta: }` | Find an episode by its GUID |
| `client.search` | `GET /v1/search` | `Page` | Search podcasts or episodes |
| `client.episodes.list_latest` | `GET /v1/episodes` | `Page` | List the latest episodes across podcasts |
| `client.categories.list` | `GET /v1/categories` | `Array` | List categories |
| `client.podcasts.batch` | `POST /v1/podcasts/batch` | `{ data:, meta: }` | Get up to 25 podcasts |
| `client.episodes.batch` | `POST /v1/episodes/batch` | `{ data:, meta: }` | Get up to 25 episodes |
| `client.podcasts.get` | `GET /v1/podcasts/{podcast_id}` | `Hash` | Get a podcast |
| `client.podcasts.list_episodes` | `GET /v1/podcasts/{podcast_id}/episodes` | `Page` | List the episodes of a podcast |
| `client.episodes.get` | `GET /v1/episodes/{episode_id}` | `Hash` | Get an episode |
| `client.transcripts.get` | `GET /v1/transcripts/{transcript_id}` | `Hash` | Get a transcript |

`get` and `list` methods return the object (`Hash`) or list (`Array`) itself. `client.podcasts.lookup`, `client.episodes.lookup`, `client.podcasts.batch`, `client.episodes.batch` return the whole response, `{ data:, meta: }`, because `meta` says how the match was made or how many were found: read the object from `[:data]`. List methods return a `Page` (see Pagination).

Parameters and fields use the API's names (`published_after`, `next_cursor`). Responses are Hashes with symbol keys. Dates are ISO 8601 strings.

## Pagination

List methods return a `CambrixAPI::PodcastData::Page`. It is `Enumerable` over every item across pages, fetching the next page only when it needs it:

```ruby
page = client.episodes.list_latest(language: ["en"], limit: 50)
page.data                                  # the items on this page
page.meta                                  # has_more, next_cursor
page = page.next_page if page.next_page?   # next_page raises ArgumentError when there is no next page

client.podcasts.list_episodes(podcast[:id]).first(250).each { |episode| puts episode[:title] }   # fetches only the pages it needs

client.podcasts.list_episodes(podcast[:id]).each_page do |each_page|
  puts "#{each_page.data.length} episodes on this page"
end
```

## Errors

Every error a request raises is a `CambrixAPI::PodcastData::PodcastDataAPIError`. An error response raises a subclass of `APIError` with `status`, `code` (e.g. `podcast_not_found`), `message`, `param` (the parameter at fault, on 400), `candidates` (the matching podcasts, on `ambiguous_identifier`) and `headers`; a success response that is not valid JSON raises `APIError` itself:

| Status | Error |
|---|---|
| 400 | `BadRequestError` |
| 401 | `AuthenticationError` |
| 403 | `PermissionDeniedError` |
| 404 | `NotFoundError` |
| 409 | `ConflictError` |
| 429 | `RateLimitError` |
| 5xx | `InternalServerError` |
| no response | `APIConnectionError`, `APITimeoutError` (a subclass of `APIConnectionError`) |

```ruby
begin
  client.podcasts.get("pod_00000000000000000000000000")
rescue CambrixAPI::PodcastData::NotFoundError => e
  puts e.code # podcast_not_found
end
```

## Retries and timeouts

Connection errors, timeouts, `408`, `429` (except `quota_exceeded`) and 5xx responses are retried 2 times with exponential backoff. When the API sends `Retry-After`, the client waits that long; if it asks for more than 60 seconds, the error is raised at once instead. `timeout` is in seconds and covers each whole attempt, including reading the response (default 60); it must be positive. A merged podcast, episode or transcript (`308`) is followed once to its canonical id on the same host.

## Versioning

Semantic versioning: new API fields and endpoints are minor releases. See the [changelog](https://github.com/cambrixapi/podcast-data-ruby/blob/main/CHANGELOG.md).

## Contributing

This library is generated from the [PodcastDataAPI OpenAPI file](https://api.podcastdataapi.com/openapi.yaml), so fixes are made in the generator. Report bugs and requests in [issues](https://github.com/cambrixapi/podcast-data-ruby/issues); see [CONTRIBUTING.md](https://github.com/cambrixapi/podcast-data-ruby/blob/main/CONTRIBUTING.md).

## Security

See [SECURITY.md](https://github.com/cambrixapi/podcast-data-ruby/blob/main/SECURITY.md).
