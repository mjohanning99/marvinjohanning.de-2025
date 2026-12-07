# frozen_string_literal: true

# {% chart "Title" "x1,x2,..." "Name:v1,v2" ["Name:v1,v2"] [ymin ymax] %}
#
# Renders a small line chart as inline SVG (no JS), one line per series.
# Colours come from the theme via the .chart-* classes in orion.css:
# the first series uses --orion-accent, the second --orion-ink-soft,
# a third --orion-gold.
class ChartTag < Liquid::Tag
	NICE_STEPS = [1, 2, 2.5, 5, 10].freeze
	X0 = 40
	X1 = 324
	Y0 = 30
	Y1 = 176
	VIEW_W = 348
	SERIES_CLASS = %w[s-a s-b s-c].freeze
	DOT_CLASS = %w[d-a d-b d-c].freeze

	def initialize(tag_name, markup, tokens)
		super
		quoted = markup.to_s.scan(/"([^"]*)"/).flatten
		@title = quoted.shift.to_s
		@labels = quoted.shift.to_s.split(",")
		@series = quoted.map do |s|
			name, vals = s.split(":", 2)
			[name, vals.to_s.split(",").map(&:to_f)]
		end
		@ymin, @ymax = markup.to_s.gsub(/"[^"]*"/, " ").split.map { |a| Float(a, exception: false) }.compact
	end

	def render(_context)
		vals = @series.flat_map { |(_, v)| v }
		span = (vals.max - vals.min).nonzero? || 1.0
		lo = @ymin || vals.min - span * 0.1
		hi = @ymax || vals.max + span * 0.1
		step = nice_step((hi - lo) / 4.0)
		ticks = []
		t = (lo / step).ceil * step
		while t <= hi + 1e-9 && ticks.size < 12
			ticks << t
			t += step
		end

		n = @labels.size
		xs = (0...n).map { |i| X0 + i * (X1 - X0).to_f / (n - 1) }
		y = ->(v) { Y1 - (v - lo) / (hi - lo) * (Y1 - Y0) }

		out = +""
		out << %(<figure class="chart-card"><svg class="chart" viewBox="0 0 #{VIEW_W} 210" role="img" aria-label="#{esc(@title)}">)
		out << %(<text class="chart-title" x="#{X0}" y="14">#{esc(@title)}</text>)

		lx = 170
		@series.each_with_index do |(name, _), i|
			out << %(<circle class="#{DOT_CLASS[i % 3]}" cx="#{lx}" cy="10" r="3.5" />)
			out << %(<text class="legend" x="#{lx + 8}" y="14">#{esc(name)}</text>)
			lx += 8 + name.length * 5.8 + 16
		end

		ticks.each do |t|
			gy = format("%.1f", y.call(t))
			out << %(<line class="grid" x1="#{X0}" y1="#{gy}" x2="#{X1}" y2="#{gy}" />)
			out << %(<text class="axis" x="#{X0 - 6}" y="#{format("%.1f", y.call(t) + 3)}" text-anchor="end">#{fmt(t)}</text>)
		end

		@labels.each_with_index do |label, i|
			out << %(<text class="axis" x="#{format("%.1f", xs[i])}" y="192" text-anchor="middle">#{esc(label)}</text>)
		end

		@series.each_with_index do |(_, values), i|
			points = values.each_with_index.map { |v, j| "#{format("%.1f", xs[j])},#{format("%.1f", y.call(v))}" }.join(" ")
			out << %(<polyline class="#{SERIES_CLASS[i % 3]}" points="#{points}" />)
			values.each_with_index do |v, j|
				out << %(<circle class="#{DOT_CLASS[i % 3]}" cx="#{format("%.1f", xs[j])}" cy="#{format("%.1f", y.call(v))}" r="3" />)
			end
		end

		out << "</svg></figure>"
		out
	end

	private

	def nice_step(raw)
		mag = 10**Math.log10(raw).floor
		NICE_STEPS.map { |m| m * mag }.find { |s| s >= raw } || raw
	end

	def fmt(v)
		v == v.round ? v.round.to_s : format("%.1f", v)
	end

	def esc(s)
		s.to_s.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
	end
end

Liquid::Template.register_tag("chart", ChartTag)