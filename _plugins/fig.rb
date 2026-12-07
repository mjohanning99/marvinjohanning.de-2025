# frozen_string_literal: true

# {% fig src [layout] [caption] %} — shorthand for the figure include.
#
#   src      path to the image; a bare filename is looked up under
#            assets/images/notes/, anything with a slash is used as-is
#   layout   main (default), breakout, left, right or small
#   caption  optional; doubles as the alt text. For a separate alt text
#            use {% include figure.html %} instead.
#
# The tag renders the same figure.html include, so the two stay in sync.
class FigTag < Liquid::Tag
	LAYOUTS = %w[main breakout left right small].freeze

	def initialize(tag_name, markup, tokens)
		super
		@markup = markup.to_s.strip
	end

	def render(context)
		src, *rest = @markup.split(/\s+/, 3)
		layout = LAYOUTS.include?(rest.first) ? rest.shift : "main"
		caption = rest.join(" ").to_s
		if caption.length > 1 && caption.start_with?('"') && caption.end_with?('"')
			caption = caption[1..-2]
		end

		context.stack do
			context["fig_src"] = src.include?("/") ? src : "/assets/images/notes/#{src}"
			context["fig_alt"] = caption
			context["fig_caption"] = caption
			context["fig_layout"] = layout
			Liquid::Template.parse(
				"{% include figure.html src=fig_src alt=fig_alt caption=fig_caption layout=fig_layout %}"
			).render(context)
		end
	end
end

Liquid::Template.register_tag("fig", FigTag)