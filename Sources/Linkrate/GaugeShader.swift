/// The speed test dial's Metal shader, compiled when the window first
/// opens.
///
/// It lives here as source, not as a compiled library, because building a
/// `.metallib` needs Xcode's separate Metal toolchain, on every machine
/// that builds Linkrate. `GaugeUniforms` in `GaugeRenderer.swift` must
/// match the struct of the same name below, field for field.
///
/// One fragment shader draws the whole dial from distances to its shapes,
/// in points from its centre, y down: a drop shadow, a raised bezel, a
/// recessed well with a groove and ticks, a domed face, and the light on
/// top (lit ticks, the arc and its glow, the needle's tip, the latency
/// scanner and the finishing ring), added over the rest. It writes
/// premultiplied sRGB, so lime comes out at the palette's exact value.
enum GaugeShader {
	static let vertexFunction = "gauge_vertex"
	static let fragmentFunction = "gauge_fragment"

	static let source = #"""
		#include <metal_stdlib>
		using namespace metal;

		struct GaugeUniforms {
		    float width;        // the view, in points
		    float height;
		    float scale;        // pixels per point
		    float radius;       // the dial, in points
		    float time;         // seconds, for the running effects
		    float fraction;     // where the needle is, 0 to 1
		    float colorMix;     // download colour 0, upload colour 1
		    float activity;     // running effects, 0 to 1
		    float pulse;        // a reading's pulse, 1 fading to 0
		    float sweep;        // the appearing sweep, 0 to 1
		    float flash;        // the finishing ring, 0 to 1
		    float motion;       // 0 with Reduce Motion, which stills the rest
		};

		struct VertexOut {
		    float4 position [[position]];
		};

		// One triangle that covers the view.
		vertex VertexOut gauge_vertex(uint id [[vertex_id]]) {
		    float2 corner = float2((id << 1) & 2, id & 2);
		    VertexOut out;
		    out.position = float4(corner * 2.0 - 1.0, 0.0, 1.0);
		    return out;
		}

		constant float startAngle = 2.35619449;   // 135 degrees, bottom left
		constant float sweepAngle = 4.71238898;   // 270 degrees round
		constant float tickSteps = 50.0;          // 51 ticks, a major every 5

		constant float3 lime = float3(0.835, 0.969, 0.051);
		constant float3 paper = float3(0.925, 0.929, 0.945);
		constant float3 white = float3(1.0);

		// How much of a pixel a shape covers, from its distance in points.
		static float cover(float distance, float scale) {
		    return saturate(0.5 - distance * scale);
		}

		static float hash(float n) {
		    return fract(sin(n * 12.9898) * 43758.5453);
		}

		// The point on a circle of `radius` at `position` round the dial.
		static float2 pointOnDial(float position, float radius) {
		    float angle = startAngle + sweepAngle * position;
		    return radius * float2(cos(angle), sin(angle));
		}

		// Distance from a ring's arc between two positions round the dial,
		// with round ends, minus its half width.
		static float arcDistance(float2 p, float r, float t, float from,
		                         float to, float ringRadius, float halfWidth) {
		    if (t >= from && t <= to) {
		        return abs(r - ringRadius) - halfWidth;
		    }
		    float toStart = length(p - pointOnDial(from, ringRadius));
		    float toEnd = length(p - pointOnDial(to, ringRadius));
		    return min(toStart, toEnd) - halfWidth;
		}

		fragment float4 gauge_fragment(VertexOut in [[stage_in]],
		                               constant GaugeUniforms& u [[buffer(0)]]) {
		    float2 p = in.position.xy / u.scale - float2(u.width, u.height) * 0.5;
		    float r = length(p);
		    float2 direction = r > 0.0 ? p / r : float2(0.0, -1.0);
		    float R = u.radius;
		    float s = u.scale;

		    // Position round the dial: 0 at the start, 1 at the end, and the
		    // gap at the bottom split between the two.
		    float relative = fmod(atan2(p.y, p.x) - startAngle + 4.0 * M_PI_F,
		                          2.0 * M_PI_F);
		    float t = relative / sweepAngle;
		    float full = 2.0 * M_PI_F / sweepAngle;
		    if (t > 0.5 + full * 0.5) { t -= full; }

		    float3 accent = mix(lime, paper, u.colorMix);
		    float3 deep = accent * 0.5;
		    float fraction = clamp(u.fraction, 0.0, 1.0);
		    float lit = max(fraction, u.sweep);
		    float shown = smoothstep(0.0, 0.012, fraction);
		    // How much the dial glows: strongly through a test, faintly when
		    // it's ready or done. Every bloom, halo and spill scales by it, and
		    // reaches further by `spread`: a test's glow is wider rather than
		    // much brighter, so lime stays lime instead of burning to yellow.
		    // Paper light reads brighter than lime at the same strength, so
		    // the upload glows a little less.
		    float glowLevel = mix(0.35, 1.2, u.activity) * mix(1.0, 0.75, u.colorMix);
		    float spread = mix(0.85, 1.7, u.activity);
		    // The view's inner circle: nothing may show beyond it.
		    float reach = min(u.width, u.height) * 0.5;

		    float bezelOuter = R;
		    float bezelInner = R * 0.935;
		    float tickOuter = R * 0.895;
		    float arcRadius = R * 0.715;
		    float domeRadius = R * 0.6;
		    float3 light = normalize(float3(-0.45, -0.8, 0.55));

		    // The drop shadow under the dial, a little below it.
		    float shadowDistance = length(p - float2(0.0, 10.0)) - R;
		    float alpha = 0.6 * exp(-max(shadowDistance, 0.0) / 16.0);
		    float3 color = float3(0.0);

		    // The dial's body, from the bezel in.
		    float3 body;
		    if (r > bezelInner) {
		        // A raised ring, lit from the top left.
		        float across = (r - (bezelOuter + bezelInner) * 0.5)
		            / ((bezelOuter - bezelInner) * 0.5);
		        across = clamp(across, -1.0, 1.0);
		        float3 normal = normalize(float3(direction * across * 0.95,
		                                         sqrt(max(1.0 - across * across, 0.04))));
		        float diffuse = saturate(dot(normal, light));
		        float specular = pow(saturate(dot(reflect(-light, normal),
		                                          float3(0.0, 0.0, 1.0))), 22.0);
		        body = mix(float3(0.055, 0.058, 0.072), float3(0.25, 0.26, 0.30),
		                   diffuse) + specular * 0.4;
		    } else if (r > domeRadius) {
		        // The recessed well.
		        body = float3(0.047, 0.049, 0.061);
		        float underBezel = exp(-(bezelInner - r) / 10.0)
		            * (0.55 + 0.45 * saturate(-direction.y));
		        body *= 1.0 - 0.75 * underBezel;
		        // The far wall catches a little light.
		        body += float3(0.06) * exp(-(bezelInner - r) / 2.5)
		            * saturate(direction.y);
		        // The groove the arc runs in.
		        float groove = abs(r - arcRadius) - 4.5;
		        body *= mix(1.0, 0.55, cover(groove, s));
		        body += float3(0.035) * exp(-abs(groove) * 1.2)
		            * saturate(direction.y) * step(arcRadius, r);
		        // The dome's shadow, cast down and out.
		        float fromDome = length(p - float2(0.0, 8.0)) - domeRadius;
		        body *= 1.0 - 0.8 * exp(-max(fromDome, 0.0) / 11.0);
		    } else {
		        // The domed face.
		        float2 onDome = p / domeRadius;
		        float3 normal = normalize(float3(onDome * 0.5, 1.0));
		        float diffuse = saturate(dot(normal, light));
		        body = mix(float3(0.06, 0.063, 0.078), float3(0.19, 0.195, 0.23),
		                   pow(diffuse, 1.6));
		        float2 glossAt = onDome - float2(-0.22, -0.52);
		        body += float3(0.09) * exp(-dot(glossAt, glossAt) * 3.5);
		        float fromEdge = domeRadius - r;
		        body += float3(0.32) * exp(-fromEdge / 1.1)
		            * (0.25 + 0.75 * saturate(-direction.y));
		        // The lit arc lights the face's lower edge.
		        float bounce = saturate(fraction * 1.6) * glowLevel * 0.75;
		        body += accent * 0.2 * bounce * exp(-fromEdge / 16.0)
		            * saturate(direction.y + 0.3);
		    }

		    // The ticks: the nearest one to this point, as a rounded line.
		    float tickPosition = clamp(round(t * tickSteps), 0.0, tickSteps);
		    bool major = fmod(tickPosition, 5.0) < 0.5;
		    float tickInner = major ? R * 0.775 : R * 0.815;
		    float across = r * sin((t * tickSteps - tickPosition)
		                           * sweepAngle / tickSteps);
		    float along = r - clamp(r, tickInner, tickOuter);
		    float tick = length(float2(across, along)) - (major ? 1.35 : 1.0);
		    float tickCover = cover(tick, s);
		    float tickAt = tickPosition / tickSteps;
		    body = mix(body, paper * (major ? 0.24 : 0.14), tickCover);

		    float bodyCover = cover(r - bezelOuter, s);
		    color = body * bodyCover + color * (1.0 - bodyCover);
		    alpha = bodyCover + alpha * (1.0 - bodyCover);

		    // Light, added over the body and the page behind: coloured light,
		    // and white-hot cores kept apart, so that clamping the coloured
		    // light keeps its hue.
		    float3 glow = float3(0.0);
		    float3 hot = float3(0.0);

		    // The latency scanner: a comet that chases round the track while
		    // the test has no speed to show.
		    float scanning = u.activity * u.motion * (1.0 - smoothstep(0.0, 0.04, fraction));
		    float head = fract(u.time * 0.62) * 1.3 - 0.15;
		    float scanTick = tickAt <= head ? exp(-(head - tickAt) * 9.0) : 0.0;

		    // Lit ticks, brightest just behind the needle.
		    float tickLit = saturate((lit - tickAt) * tickSteps + 1.0)
		        * smoothstep(0.0, 0.006, lit);
		    float nearTip = exp(-max(lit - tickAt, 0.0) * tickSteps / 3.0);
		    float ramp = mix(0.4, 1.0, saturate(tickAt / max(lit, 0.02)));
		    float tickLight = max(tickLit * (ramp + 0.45 * nearTip), scanTick * scanning);
		    glow += accent * tickLight * tickCover * mix(0.8, 1.1, u.activity);
		    glow += accent * exp(-max(tick, 0.0) / (2.4 * spread)) * 0.3 * glowLevel
		        * max(tickLit * (0.35 + 0.65 * nearTip), scanTick * scanning);

		    // The arc: a lit tube from the start to the needle, with a glow.
		    float flashLight = u.flash > 0.0 ? pow(1.0 - u.flash, 2.0) : 0.0;
		    if (fraction > 0.0005) {
		        float arc = arcDistance(p, r, t, 0.0, fraction, arcRadius, 3.0);
		        float arcCover = cover(arc, s);
		        float toTip = saturate(t / fraction);
		        float3 tube = mix(deep, accent, toTip);
		        float core = saturate(1.0 - abs(r - arcRadius) / 3.0);
		        tube = tube * (0.8 + 0.35 * core);
		        float tubeHot = pow(core, 4.0) * 0.3 * toTip;

		        // Glints running along the arc toward the needle, faster as
		        // the speed climbs: each a soft head with a fading tail.
		        float flow = t * 20.0 - u.time * (0.7 + 2.6 * fraction);
		        float within = fract(flow);
		        float streak = pow(smoothstep(0.0, 0.85, within), 3.0)
		            * (1.0 - smoothstep(0.85, 0.97, within))
		            * step(0.55, hash(floor(flow)));
		        streak *= u.activity * u.motion * step(t, fraction);
		        tube += accent * 0.45 * streak;
		        tubeHot += 0.3 * streak;

		        float brighten = 1.0 + 0.5 * u.pulse * toTip + 0.8 * flashLight;
		        glow += tube * arcCover * brighten;
		        hot += white * tubeHot * arcCover * brighten;
		        float out = max(arc, 0.0);
		        float bloom = exp(-out / (6.0 * spread)) * 0.5
		            + exp(-out / (20.0 * spread)) * 0.16;
		        glow += mix(deep, accent, toTip) * bloom * (1.0 - arcCover) * shown
		            * glowLevel * brighten;
		    }

		    // The needle's tip: a hot core, a halo that swells with each
		    // reading, and a short flare along the arc.
		    float2 tip = pointOnDial(fraction, arcRadius);
		    float2 fromTip = p - tip;
		    float tipDistance = length(fromTip);
		    float coreRadius = 3.4 + 1.4 * u.pulse;
		    float tipCore = cover(tipDistance - coreRadius, s) * shown;
		    glow += accent * 0.3 * tipCore;
		    hot += white * 0.7 * tipCore;
		    glow += accent * exp(-tipDistance / ((8.0 + 6.0 * u.pulse) * spread))
		        * (0.6 * glowLevel + 0.7 * u.pulse) * shown;
		    float tipAngle = startAngle + sweepAngle * fraction;
		    float2 tangent = float2(-sin(tipAngle), cos(tipAngle));
		    float alongTip = dot(fromTip, tangent);
		    float acrossTip = dot(fromTip, float2(cos(tipAngle), sin(tipAngle)));
		    glow += accent * exp(-abs(acrossTip) / 1.3 - abs(alongTip) / (15.0 * spread))
		        * 0.4 * glowLevel * shown;

		    // The scanner's comet on the track.
		    if (scanning > 0.001) {
		        float behind = head - t;
		        float trail = (behind >= 0.0 && t >= 0.0 && t <= 1.0)
		            ? exp(-behind * 7.0) : 0.0;
		        float track = abs(r - arcRadius) - 2.4;
		        glow += accent * trail * cover(track, s) * scanning;
		        glow += accent * trail * exp(-max(track, 0.0) / (6.0 * spread)) * 0.4
		            * glowLevel * scanning;
		        if (head >= 0.0 && head <= 1.0) {
		            float headDistance = length(p - pointOnDial(head, arcRadius));
		            float headCore = cover(headDistance - 3.0, s) * scanning;
		            glow += accent * 0.4 * headCore;
		            hot += white * 0.6 * headCore;
		            glow += accent * exp(-headDistance / (9.0 * spread)) * 0.6
		                * glowLevel * scanning;
		        }
		    }

		    // The finishing ring, spreading out from the face.
		    if (flashLight > 0.0) {
		        float eased = 1.0 - pow(1.0 - u.flash, 3.0);
		        float ringRadius = mix(domeRadius, R * 1.3, eased);
		        float ring = abs(r - ringRadius) - mix(4.0, 0.8, u.flash);
		        glow += accent * (cover(ring, s) * 0.55
		                          + exp(-max(ring, 0.0) / 10.0) * 0.35) * flashLight;
		    }

		    // A pool of light round the dial as it fills, through a test. It
		    // dies out before the view's inner circle, so the view's square
		    // never shows.
		    glow += accent * exp(-max(r - R, 0.0) / 34.0) * step(R, r)
		        * (1.0 - smoothstep(R, reach, r))
		        * 0.15 * fraction * (0.1 + 0.9 * u.activity);

		    // Where light overflows, scale it back as a whole rather than
		    // clipping each channel: clipping turns lime yellow. The white
		    // cores go on after.
		    color += glow;
		    float peak = max(color.r, max(color.g, color.b));
		    if (peak > 1.0) { color /= peak; }
		    color = min(color + hot, float3(1.0));
		    // The drop shadow and the finishing ring reach the view's inner
		    // circle; fade them out before it, so neither ends in a line.
		    float edgeFade = 1.0 - smoothstep(reach - 24.0, reach, r);
		    return float4(color, alpha) * edgeFade;
		}
		"""#
}
