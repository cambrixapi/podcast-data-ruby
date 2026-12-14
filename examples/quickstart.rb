require "cambrixapi/podcast_data"

query = ARGV[0] || "history"
client = CambrixAPI::PodcastData::Client.new

def clock(seconds)
  return "--:--" if seconds.nil?

  whole = seconds.floor
  format("%02d:%02d", whole / 60, whole % 60)
end

def run(client, query)
  client.search(q: query, type: "episode", has_transcript: true, limit: 10).data.each do |result|
    episode = client.episodes.get(result[:id])
    available = episode[:transcripts].find { |item| item[:status] == "available" }
    next if available.nil?

    podcast = client.podcasts.get(episode[:podcast_id])
    puts "Podcast: #{podcast[:title] || '(untitled)'} (#{podcast[:id]})"
    puts "Latest episodes:"
    client.podcasts.list_episodes(podcast[:id], limit: 5).data.each do |item|
      puts "  #{item[:published_at]&.slice(0, 10) || 'undated'}  #{item[:title] || '(untitled)'}"
    end

    transcript = client.transcripts.get(available[:id], include: "segments")
    puts "Transcript of \"#{episode[:title] || '(untitled)'}\":"
    (transcript[:segments] || []).first(5).each do |segment|
      puts "  [#{clock(segment[:start_seconds])}] #{segment[:text]}"
    end
    return
  end
  puts "No episode with transcript text found for \"#{query}\"."
end

begin
  run(client, query)
rescue CambrixAPI::PodcastData::APIError => e
  warn "API error #{e.status} #{e.code}: #{e.message}"
  exit 1
end
