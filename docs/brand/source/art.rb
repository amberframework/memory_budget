#!/usr/bin/ruby
# Draws memory_budget's README art into docs/brand/: hero, badges, link-preview card source.
# The two bars replay the README's process_memory example: a 67108864-byte
# limit passes (exit 0) and a 1024-byte limit fails (exit 2).
require_relative "art_kit"
ArtKit.setup(ARGV[0], ARGV[1], File.expand_path("..", __dir__))
K = ArtKit

def bar(p, y, label, used_ratio, limit_x, verdict, color, klass)
  fill_w = (used_ratio * 440).round
  <<-B
<g transform="translate(0 #{y})">
  #{K.text_at("FiraMono-Medium", 14, label, left: 0, baseline: 0, fill: p[:muted], tracking: 0.04)}
  <rect x="0" y="14" width="440" height="26" rx="13" fill="#{p[:track]}"/>
  <rect x="0" y="14" width="#{fill_w}" height="26" rx="13" fill="#{color}" class="#{klass}"/>
  <rect x="#{limit_x}" y="6" width="3" height="42" rx="1.5" fill="#{p[:text]}"/>
  #{K.text_at("FiraMono-Medium", 14, verdict, left: 440, baseline: 0, fill: color, anchor: :end, tracking: 0.06)}
</g>
  B
end

def motif(p)
  <<-M
<g transform="translate(0 40)">
  <rect x="-24" y="-20" width="488" height="300" rx="16" fill="#{p[:panel]}" stroke="#{p[:edge]}" stroke-width="1.5"/>
  #{K.text_at("FiraSans-SemiBold", 18, "process_memory", left: 0, baseline: 14, fill: p[:text])}
  #{bar(p, 64, "LIMIT 64 MiB  /  USED 8 MiB", 0.125, 438, "EXIT 0  PASS", p[:good], "grow")}
  #{bar(p, 160, "LIMIT 1 KiB  /  USED 8 MiB", 1.0, 24, "EXIT 2  FAIL", p[:bad], "grow2")}
  #{K.text_at("FiraMono-Medium", 12, "THE TICK MARKS THE LIMIT. NOT TO SCALE.", left: 0, baseline: 254, fill: p[:muted], tracking: 0.1)}
</g>
  M
end

CSS = <<-CSS
  .grow { transform-box: fill-box; transform-origin: left; animation: grow 1.6s cubic-bezier(.2,.7,.2,1) .4s both; }
  .grow2 { transform-box: fill-box; transform-origin: left; animation: grow 2.2s cubic-bezier(.2,.7,.2,1) 1.2s both; }
  @keyframes grow { from { transform: scaleX(0); } to { transform: scaleX(1); } }
CSS

ArtKit::PALETTES.each do |mode, p|
  body = K.ground(p, 1280, 440) +
    K.hero_text(p, name: "Memory Budget", kicker: "Crystal shard  /  specs and CI", headline: ["A memory limit", "that fails the build."],
                subline: ["Typed budgets for allocations, processes,", "C libraries and compilers."]) +
    %(<g transform="translate(740 50)">#{motif(p)}</g>)
  K.write("hero-#{mode}.svg", K.svg(1280, 440, "Memory Budget",
    "Two bars measure the same 8 MiB of use. Against a 64 MiB limit the bar stays short and the check exits 0; against a 1 KiB limit it runs past the tick and the check exits 2.", CSS, body))
  K.write("badges-#{mode}.svg", K.badge_row(p, [["language", "Crystal 1.22.3"], ["toolchain", "crystal-alpha"], ["verdict", "exit 0 or 2"], ["license", "MIT"]],
    "Memory Budget facts", "Crystal 1.22.3, crystal-alpha toolchain, exit code 0 on pass and 2 on failure, MIT license."))
end
K.write("social.svg", K.social(ArtKit::PALETTES["dark"], name: "Memory Budget", line1: "A memory limit", line2: "that fails the build.",
  motif: motif(ArtKit::PALETTES["dark"])))
