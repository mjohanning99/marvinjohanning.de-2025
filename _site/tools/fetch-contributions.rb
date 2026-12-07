#!/usr/bin/env ruby
# frozen_string_literal: true

# Fetch my pull requests and issues from GitHub repos and write them as a
# Jekyll page, grouped by project, each entry with the patch behind it: the
# PR diff for pull requests, the delivery commit's diff (or a block patch
# from patches/) for issues. Extra contributions that were credited without
# my own PR or issue (a co-authored feature, a trailer in someone else's
# commit) are listed under the project in tools/contributions.yml.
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
require 'base64'

ROOT = File.expand_path('..', __dir__)
DIFF_CAP = 1500 # lines of diff embedded per entry before truncating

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

def entries_for(repo, author, extra)
  prs = JSON.parse(gh('pr', 'list', '--repo', repo, '--author', author, '--state', 'all', '--limit', '100',
                      '--json', 'number,title,state,url,createdAt'))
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

lines = []
lines << "---"
lines << "layout: default"
lines << "title: \"marvinjohanning.de — Contributions\""
lines << "description: \"My pull requests and issues in the open-source projects I contribute to, each with the patch behind it.\""
lines << "---"
lines << ""
lines << "# Contributions"
lines << ""
lines << (cfg['intro'] || "Everything I contributed to open source, grouped by project: my pull requests and my issues, each with the patch or the delivery commit behind it.")
lines << ""
lines << "<!-- Generated by tools/fetch-contributions.rb on #{Date.today}; edit the script or #{File.basename(cfg_path)}, not this file. -->"

total = 0
projects.each do |project|
  repo = project['repo']
  entries = entries_for(repo, project['author'] || author_default, project['extra'])
  total += entries.size

  lines << "## [#{repo}](https://github.com/#{repo})"
  lines << ""
  lines << project['description'].to_s.strip
  lines << ""

  entries.each do |entry|
    lines << "### #{entry['kind']} [##{entry['number']}](#{entry['url']}) — #{entry['title']}"
    lines << ""
    meta = +"**#{entry['state']}** #{entry['date']}"
    landed = nil
    if entry['patch'] == 'pr' || entry['patch'].nil?
      begin
        commit = delivery_commit(repo, entry['number'], entry['kind'])
        landed = commit_meta(repo, commit['sha']) if commit
      rescue StandardError => e
        warn "landed-commit lookup failed for #{entry['kind']} #{entry['number']}: #{e.message}"
        landed = nil
      end
    end
    meta << " · landed as [#{landed['sha']}](#{landed['url']}) (#{landed['date']})" if landed
    lines << meta.to_s
    lines << ""
    lines << entry['blurb'] if entry['blurb']
    begin
      patch, = fetch_patch(repo, entry)
      if patch
        diff = patch.lines
        shown = diff.first(DIFF_CAP)
        lines << "<details>"
        lines << "<summary>The patch#{diff.size > DIFF_CAP ? " (first #{DIFF_CAP} of #{diff.size} lines)" : ''}</summary>"
        lines << "<pre><code class=\"language-diff\">#{CGI.escapeHTML(shown.join)}</code></pre>"
        lines << "</details>"
      elsif landed
        lines << "My part is the report and diagnosis in the issue above; the delivery commit above carries the fix."
      end
    rescue StandardError => e
      lines << "_Patch could not be fetched (#{e.message})._"
    end
    lines << ""
  end
end

File.write(File.join(ROOT, out), lines.join("\n") + "\n")
puts "wrote #{out}: #{total} entries over #{projects.size} project(s)"
