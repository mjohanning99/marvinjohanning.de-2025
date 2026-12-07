#!/usr/bin/env ruby
# frozen_string_literal: true

# Fetch my pull requests and issues from GitHub repos and write them as a
# Jekyll page grouped by project, plus one page per contribution that
# mirrors the GitHub thread: body, comments and the full patch.
#
#   contributions.md            index: project sections with a card per entry
#   contributions/<kind>-<n>.md the mirror page for each entry
#
# Usage:
#   ruby tools/fetch-contributions.rb [--out FILE] [--config FILE]
#
# Defaults and the project list come from tools/contributions.yml.

require 'json'
require 'yaml'
require 'cgi'
require 'open3'
require 'date'
require 'fileutils'
require 'base64'

ROOT = File.expand_path('..', __dir__)
OUT_DIR = 'contributions'
DIFF_CAP = 2000 # lines of diff embedded per page before truncating

args = ARGV.dup
cfg_path = File.join(ROOT, 'tools', 'contributions.yml')
out = nil
while (arg = args.shift)
  case arg
  when '--out' then out = args.shift
  when '--config' then cfg_path = args.shift
  else abort "unknown argument #{arg}"
  end
end

cfg = File.exist?(cfg_path) ? (YAML.safe_load(File.read(cfg_path)) || {}) : {}
author_default = cfg['author']
out ||= cfg['out'] || 'contributions.md'
projects = cfg['projects'] || []
abort "no projects in #{cfg_path}" if projects.empty?

def gh(*args)
  out, err, status = Open3.capture3('gh', *args)
  abort "gh #{args.first(3).join(' ')} failed:\n#{err}" unless status.success?
  out
end

def plain(text)
  s = text.to_s
  s = s.gsub(/\[([^\]]+)\]\([^)]+\)/, '\1') # links become their text
  s = s.gsub(/^[#>\s]+/, '')                # drop markdown headings and quotes
  s = s.gsub(/[`*_]/, '')                   # emphasis and code marks
  s.strip.gsub(/\s+/, ' ')
end

def snippet(text, limit = 220)
  s = plain(text)
  s.length > limit ? "#{s[0, limit].rstrip}…" : s
end

def commit_meta(repo, sha)
  json = JSON.parse(gh('api', "repos/#{repo}/commits/#{sha}"))
  {
    'sha' => json['sha'][0, 10],
    'url' => json['html_url'],
    'date' => json['commit']['author']['date'].to_s[0, 10],
    'subject' => json['commit']['message'].to_s.split("\n").first,
  }
end

# The delivery commit that names "issue #N" or "PR #N" in its subject,
# skipping worklog and wip commits that only mention it.
def delivery_commit(repo, number, kind)
  needle = kind.to_s.downcase == 'pr' ? "PR ##{number}" : "issue ##{number}"
  items = JSON.parse(gh('api', "search/commits?q=#{CGI.escape("repo:#{repo} \"#{needle}\"")}&per_page=20")).fetch('items', [])
  items.find do |item|
    subject = item.dig('commit', 'message').to_s.split("\n").first
    subject !~ /\A(WORKLOG|wip|records)/i && subject.include?(needle)
  end
end

def block_patch(repo, block)
  names = JSON.parse(gh('api', "repos/#{repo}/contents/patches")).map { |f| f['name'] }
  name = names.find { |n| n.start_with?("#{block}-") }
  abort "no patch file starting with #{block}- in patches/" unless name
  Base64.decode64(gh('api', "repos/#{repo}/contents/patches/#{name}", '--jq', '.content').tr("\n", ''))
end

def fetch_patch(repo, entry)
  case entry['patch'].to_s
  when 'pr' then [gh('pr', 'diff', entry['number'].to_s, '--repo', repo), nil]
  when /^commit:(.+)$/ then [gh('api', '-H', 'Accept: application/vnd.github.diff', "repos/#{repo}/commits/#{Regexp.last_match(1)}"), nil]
  when /^block:(.+)$/ then [block_patch(repo, Regexp.last_match(1)), nil]
  else [nil, nil]
  end
end

def body_of(repo, number)
  gh('api', "repos/#{repo}/issues/#{number}", '--jq', '.body // ""').to_s
end

def comments_of(repo, entry)
  comments = JSON.parse(gh('api', "repos/#{repo}/issues/#{entry['number']}/comments",
                           '--jq', '[.[] | {user: .user.login, date: .created_at, path: null, body: .body}]'))
  if entry['kind'] == 'PR'
    comments += JSON.parse(gh('api', "repos/#{repo}/pulls/#{entry['number']}/comments",
                              '--jq', '[.[] | {user: .user.login, date: .created_at, path: .path, body: .body}]'))
  end
  comments.sort_by { |c| c['date'].to_s }
end

def entries_for(repo, author, extra)
  prs = JSON.parse(gh('pr', 'list', '--repo', repo, '--author', author, '--state', 'all', '--limit', '100',
                      '--json', 'number,title,state,mergedAt,url,createdAt'))
  issues = JSON.parse(gh('issue', 'list', '--repo', repo, '--author', author, '--state', 'all', '--limit', '100',
                         '--json', 'number,title,state,url,createdAt'))

  entries = prs.map do |pr|
    { 'kind' => 'PR', 'number' => pr['number'], 'title' => pr['title'], 'url' => pr['url'],
      'state' => pr['mergedAt'] ? 'merged' : pr['state'].downcase, 'date' => pr['createdAt'][0, 10],
      'patch' => 'pr', 'blurb' => nil }
  end + issues.map do |issue|
    { 'kind' => 'Issue', 'number' => issue['number'], 'title' => issue['title'], 'url' => issue['url'],
      'state' => issue['state'].downcase, 'date' => issue['createdAt'][0, 10],
      'patch' => nil, 'blurb' => nil }
  end

  # Extra credits from the config: merged into the matching issue entry or added.
  (extra || []).each do |extra_entry|
    target = entries.find { |e| e['number'] == extra_entry['number'] }
    if target
      target.merge!(extra_entry.reject { |k, _| k == 'number' })
    else
      meta = JSON.parse(gh('issue', 'view', extra_entry['number'].to_s, '--repo', repo, '--json', 'title,url,state,createdAt'))
      entries << extra_entry.merge(
        'kind' => extra_entry['kind'] || 'Issue',
        'title' => meta['title'],
        'url' => meta['url'],
        'state' => extra_entry['state'] || meta['state'].downcase,
        'date' => meta['createdAt'].to_s[0, 10]
      )
    end
  end

  entries.sort_by! { |e| [e['kind'] == 'PR' ? 0 : 1, e['number']] }
  entries
end

def initials(login)
  s = login.to_s.gsub(/[^A-Za-z0-9]/, '').upcase
  s.empty? ? '?' : s[0, 2]
end

# Iconoir icons ship as Jekyll includes in _includes/icons; inline them so
# they take the surrounding text colour.
def icon(name)
  File.read(File.join(ROOT, '_includes/icons', "#{name}.html")).strip.gsub(/\n\s*/, ' ')
end

KIND_ICON = { 'PR' => 'git-pull-request', 'Issue' => 'bug' }.freeze

# A fenced block Rouge can highlight. The fence must not occur anywhere in
# the patch (patches of markdown files contain backtick fences, and kramdown
# closes a fence even when it is indented), so step up a fence character
# when the patch would close it early.
def diff_block(diff)
  lines = diff.lines
  shown = lines.first(DIFF_CAP)
  fence =
    if diff.include?('```')
      diff.include?('~~~') ? '````' : '~~~'
    else
      '```'
    end
  note = lines.size > DIFF_CAP ? " (first #{DIFF_CAP} of #{lines.size} lines)" : ''
  [fence, shown, note]
end

index = []
index << "---"
index << "layout: default"
index << "title: \"marvinjohanning.de — Contributions\""
index << "description: \"My pull requests and issues in the open-source projects I contribute to, each with the patch behind it.\""
index << "---"
index << ""
index << "# Contributions"
index << ""
index << (cfg['intro'] || "Everything I contributed to open source, grouped by project: my pull requests and my issues, each with the patch or the delivery commit behind it.")
index << ""
index << "<!-- Generated by tools/fetch-contributions.rb on #{Date.today}; edit the script or #{File.basename(cfg_path)}, not this file. -->"

total = 0
projects.each do |project|
  repo = project['repo']
  entries = entries_for(repo, project['author'] || author_default, project['extra'])
  total += entries.size

  index << "## [#{repo}](https://github.com/#{repo})"
  index << ""
  index << project['description'].to_s.strip
  index << ""
  pr_cards = []
  issue_cards = []
  entries.each do |entry|
    slug = "#{entry['kind'].downcase}-#{entry['number']}"
    landed = nil
    if entry['patch'] == 'pr' || entry['patch'].nil?
      begin
        commit = delivery_commit(repo, entry['number'], entry['kind'])
        landed = commit_meta(repo, commit['sha']) if commit
      rescue StandardError => e
        warn "landed-commit lookup failed for #{entry['kind']} #{entry['number']}: #{e.message}"
      end
    end
    entry['landed'] = landed

    body = body_of(repo, entry['number'])
    comments = comments_of(repo, entry)
    patch, = fetch_patch(repo, entry)

    # The mirror page: body, discussion and the patch.
    detail = []
    detail << "---"
    detail << "layout: default"
    # Titles and descriptions come from GitHub and can contain quotes;
    # inspect() escapes them so the YAML frontmatter stays valid.
    detail << "title: #{"#{entry['kind']} ##{entry['number']} — #{plain(entry['title'])} — marvinjohanning.de".inspect}"
    detail << "description: #{snippet(body, 150).inspect}"
    detail << "---"
    detail << ""
    detail << '<p><a class="orion-key" href="/contributions.html">← All contributions</a></p>'
    detail << ""
    detail << "# #{icon(KIND_ICON.fetch(entry['kind'], 'code'))} #{entry['kind']} [##{entry['number']}](#{entry['url']}) — #{entry['title']}"
    detail << ""
    meta = +"**#{entry['state']}** #{entry['date']}"
    meta << " · landed as [#{landed['sha']}](#{landed['url']}) (#{landed['date']})" if landed
    meta << " · [on GitHub](#{entry['url']})"
    detail << meta.to_s
    detail << ""
    detail << entry['blurb'] if entry['blurb']
    detail << ""
    detail << "## The #{entry['kind'].downcase == 'pr' ? 'pull request' : 'report'}"
    detail << ""
    detail << (body.strip.empty? ? "_No description._" : body.strip)
    detail << ""
    unless comments.empty?
      detail << "## Discussion"
      detail << ""
      detail << '<div class="orion-stack">'
      comments.each do |c|
        head = +"· #{c['date'].to_s[0, 10]}"
        head << " · on `#{c['path']}`" if c['path']
        detail << '<div class="orion-card contrib-comment" markdown="1">'
        detail << "<p class=\"contrib-head\"><span class=\"contrib-avatar\">#{initials(c['user'])}</span> <b>@#{c['user']}</b> <span class=\"orion-quiet\">#{head}</span></p>"
        detail << ""
        detail << c['body'].to_s.strip
        detail << ""
        detail << "</div>"
        detail << ""
      end
      detail << "</div>"
      detail << ""
    end
    if patch
      fence, shown, note = diff_block(patch)
      detail << "## The patch#{note}"
      detail << ""
      detail << "#{fence}diff"
      detail.concat(shown.map { |l| l.chomp })
      detail << fence
      detail << ""
    elsif landed
      detail << "My part is the report and diagnosis in the issue above; the delivery commit above carries the fix."
      detail << ""
    end
    FileUtils.mkdir_p(File.join(ROOT, OUT_DIR))
    File.write(File.join(ROOT, OUT_DIR, "#{slug}.md"), detail.join("\n") + "\n")

    # The card on the index page: quiet meta line, then the title.
    card = +"<a class=\"orion-card\" href=\"/contributions/#{slug}.html\">"
    card << "<span class=\"orion-key is-small go\">View →</span>"
    card << "<p class=\"cc-meta\">#{icon(KIND_ICON.fetch(entry['kind'], 'code'))} #{entry['kind']} ##{entry['number']} · #{entry['state']} · #{entry['date']}</p>"
    card << "<p class=\"cc-title\"><b>#{plain(entry['title'])}</b></p>"
    card << "<p>#{snippet(entry['blurb'] || body)}</p>"
    card << "</a>"
    (entry['kind'] == 'PR' ? pr_cards : issue_cards) << card
  end

  # Pull requests and issues in two groups, like the projects page.
  { 'Pull requests' => pr_cards, 'Issues' => issue_cards }.each do |heading, cards|
    next if cards.empty?
    index << "### #{heading}"
    index << ""
    index << '<div class="orion-stack">'
    index.concat(cards)
    index << "</div>"
    index << ""
  end
end

File.write(File.join(ROOT, out), index.join("\n") + "\n")
puts "wrote #{out}: #{total} entries over #{projects.size} project(s), #{total} detail pages in #{OUT_DIR}/"
