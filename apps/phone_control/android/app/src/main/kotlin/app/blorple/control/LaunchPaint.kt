package app.blorple.control

import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.HardwareRenderer
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.RenderNode
import android.graphics.RuntimeShader
import android.graphics.Shader
import android.hardware.HardwareBuffer
import android.media.ImageReader
import android.os.Build
import androidx.annotation.RequiresApi
import kotlin.math.cos
import kotlin.math.sin
import kotlin.random.Random

/** Paints one moment of a [LaunchMotion] on the graphics chip. */
@RequiresApi(Build.VERSION_CODES.TIRAMISU)
class LaunchPaint(width: Float, height: Float, corner: Float, dp: Float) {
    val shader = RuntimeShader(CODE).apply {
        setFloatUniform("screen", width, height)
        setFloatUniform("corner", corner)
        setFloatUniform("dp", dp)
        setFloatUniform("points", POINTS)
        setInputBuffer(
            "clouds",
            BitmapShader(clouds, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT).apply {
                filterMode = BitmapShader.FILTER_MODE_LINEAR
            },
        )
    }

    fun show(now: LaunchMotion, seconds: Float) = with(shader) {
        setFloatUniform("at", now.x, now.y)
        setFloatUniform("size", now.size)
        setFloatUniform("turn", cos(now.turn), sin(now.turn))
        setFloatUniform("swell", now.swell)
        setFloatUniform("eyes", now.eyes)
        setFloatUniform("liquid", now.liquid)
        setFloatUniform("hole", now.hole, now.holeSwell, now.holeSoft)
        setFloatUniform("shine", now.shine)
        setFloatUniform("reach", now.reach)
        setFloatUniform("light", now.light)
        setFloatUniform("behind", now.behind)
        setFloatUniform("time", seconds)
    }

    companion object {
        /**
         * The outline of the pointer from branding/icon.svg, around its middle
         * and with half its height as 1. Its corners are rounded by the code.
         */
        private val POINTS = floatArrayOf(
            360f, 330f, 360f, 690f, 462f, 604f, 532f, 742f, 604f, 706f, 536f, 572f, 668f, 560f,
        ).also { for (i in it.indices) it[i] = (it[i] - if (i % 2 == 0) 490f else 530f) / 250f }

        /**
         * Paints one tiny picture that nobody sees. Without it the graphics chip
         * works the code out during the first leap, which stutters.
         */
        fun warmUp() {
            val side = 64
            val motion = LaunchMotion(side.toFloat(), side.toFloat(), 1f, 32f, 32f)
            motion.at(LaunchMotion.BURST + 120f)
            val picture = LaunchPaint(side.toFloat(), side.toFloat(), 8f, 1f)
            picture.show(motion, 0f)
            val images = ImageReader.newInstance(
                side, side, PixelFormat.RGBA_8888, 2,
                HardwareBuffer.USAGE_GPU_COLOR_OUTPUT or HardwareBuffer.USAGE_GPU_SAMPLED_IMAGE,
            )
            val node = RenderNode("launch").apply { setPosition(0, 0, side, side) }
            node.beginRecording().drawPaint(Paint().apply { shader = picture.shader })
            node.endRecording()
            HardwareRenderer().apply {
                isOpaque = false
                setSurface(images.surface)
                setContentRoot(node)
                start()
                createRenderRequest().setWaitForPresent(true).syncAndDraw()
                destroy()
            }
            images.close()
        }

        private const val TILE = 256

        /** Two kinds of soft noise that go on without a seam. */
        private val clouds: Bitmap by lazy {
            val red = noise(7)
            val green = noise(23)
            val pixels = IntArray(TILE * TILE) {
                -0x1000000 or ((red[it] * 255).toInt() shl 16) or ((green[it] * 255).toInt() shl 8)
            }
            Bitmap.createBitmap(pixels, TILE, TILE, Bitmap.Config.ARGB_8888)
        }

        private fun noise(seed: Int): FloatArray {
            val out = FloatArray(TILE * TILE)
            val random = Random(seed)
            var cells = 4
            var strength = 1f
            repeat(4) {
                val grid = FloatArray(cells * cells) { random.nextFloat() }
                val step = TILE / cells
                for (y in 0 until TILE) for (x in 0 until TILE) {
                    val column = x / step
                    val row = y / step
                    val u = (x % step / step.toFloat()).let { it * it * (3 - 2 * it) }
                    val v = (y % step / step.toFloat()).let { it * it * (3 - 2 * it) }
                    fun at(c: Int, r: Int) = grid[r % cells * cells + c % cells]
                    val top = at(column, row) + (at(column + 1, row) - at(column, row)) * u
                    val low = at(column, row + 1) + (at(column + 1, row + 1) - at(column, row + 1)) * u
                    out[y * TILE + x] += strength * (top + (low - top) * v)
                }
                cells *= 2
                strength /= 2
            }
            val least = out.min()
            val most = out.max()
            for (i in out.indices) out[i] = (out[i] - least) / (most - least)
            return out
        }

        private const val CODE = """
uniform float2 screen;
uniform float corner;
uniform float dp;
uniform float2 points[7];
uniform float2 at;
uniform float size;
uniform float2 turn;
uniform float swell;
uniform float eyes;
uniform float liquid;
uniform float3 hole;
uniform float shine;
uniform float reach;
uniform float light;
uniform float behind;
uniform float time;
uniform shader clouds;

// How far a place is from the outline of the pointer; below 0 is inside.
float pointer(float2 p) {
    float2 b = points[6];
    float d = 1000.0;
    float s = 1.0;
    for (int i = 0; i < 7; i++) {
        float2 a = points[i];
        float2 e = b - a;
        float2 w = p - a;
        float2 g = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
        d = min(d, dot(g, g));
        bool under = p.y >= a.y;
        bool above = p.y < b.y;
        bool left = e.x * w.y > e.y * w.x;
        if ((under && above && left) || (!under && !above && !left)) s = -s;
        b = a;
    }
    return s * sqrt(d) - 0.172;
}

float pill(float2 p, float2 reaches) {
    float2 q = abs(p) - reaches + reaches.x;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - reaches.x;
}

// The gradient of the icon: pink, violet, blue and a light blue.
float3 skin(float2 q) {
    float t = clamp(dot(q - float2(-0.68, -0.96), float2(0.378, 0.561)) / 1.216, 0.0, 1.0);
    float3 c = mix(float3(0.95, 0.60, 0.95), float3(0.62, 0.29, 0.98), smoothstep(0.0, 0.28, t));
    c = mix(c, float3(0.16, 0.13, 0.95), smoothstep(0.28, 0.58, t));
    c = mix(c, float3(0.08, 0.31, 0.96), smoothstep(0.58, 0.85, t));
    return mix(c, float3(0.13, 0.71, 0.98), smoothstep(0.85, 1.0, t));
}

half4 main(float2 p) {
    float2 v = p - at;
    float2 q = float2(v.x * turn.x + v.y * turn.y, v.y * turn.x - v.x * turn.y) / size;

    // Clouds that fold into each other, and grow with the pointer.
    float2 u = v / dp * 0.36;
    float2 a = clouds.eval(u * 0.45 + time * float2(9.0, -14.0)).rg - 0.5;
    float2 b = clouds.eval(u * 0.8 + a * 80.0 + 40.0).rg - 0.5;
    float n = clouds.eval(u + b * 62.0 - time * float2(0.0, 22.0)).r;
    float m = clouds.eval(u * 0.6 - a * 70.0 + 130.0).g;
    float3 wave = mix(float3(0.05, 0.04, 0.52), float3(0.13, 0.27, 1.0), smoothstep(0.22, 0.48, n));
    wave = mix(wave, float3(0.33, 0.64, 1.0), smoothstep(0.46, 0.68, n));
    wave = mix(wave, float3(0.74, 0.88, 1.0), smoothstep(0.68, 0.92, n));
    wave = mix(wave, float3(0.46, 0.25, 1.0), 0.75 * smoothstep(0.5, 0.75, m));

    // The body, with light under its rim.
    float d = pointer(q) * size - swell;
    d += a.x * liquid * min(swell, 60.0 * dp) * 0.5;
    float3 body = skin(q);
    body = mix(body, float3(0.86, 0.90, 1.0), 0.8 * exp(min(d, 0.0) / (size * 0.085)));
    float2 eye = float2(abs(q.x + 0.068) - 0.16, q.y + 0.144);
    float open = max(eyes, 0.02);
    float look = pill(eye, float2(0.068, max(0.168 * open, 0.068)));
    body = mix(body, float3(1.0), clamp(0.5 - look * size, 0.0, 1.0) * smoothstep(0.0, 0.35, eyes));
    float3 rim = wave + 0.55 * exp(min(d, 0.0) / (5.0 * dp));
    float3 color = mix(body, rim, liquid);
    float cover = clamp(0.5 - d, 0.0, 1.0);

    // The hole, a piece of clear glass in the shape of the pointer.
    float glint = 0.0;
    if (hole.x > 1.0) {
        float h = pointer(q * size / hole.x) * hole.x - hole.y;
        color *= 1.0 - 0.55 * shine * exp(-max(h, 0.0) / (9.0 * dp));
        cover *= smoothstep(-hole.z, hole.z, h);
        float side = max(dot(normalize(v), float2(0.55, 0.83)), 0.0);
        float line = (h + 4.0 * dp) / (1.8 * dp);
        glint = shine * (0.12 + 0.88 * side) * exp(-line * line);
    }

    // The way out to the edges of the screen.
    float2 k = abs(p - screen * 0.5) - screen * 0.5 + corner;
    float depth = corner - length(max(k, 0.0)) - min(max(k.x, k.y), 0.0);
    float inward = min(depth + (n - 0.5) * 220.0 * dp, depth * 2.0);
    cover *= 1.0 - smoothstep(reach * 0.25, reach, inward);
    color += 0.32 * exp(-max(depth, 0.0) / (3.5 * dp));
    cover *= light;

    float shade = 0.34 * behind;
    shade += (1.0 - shade) * 0.4 * (1.0 - liquid) * exp(-max(d, 0.0) / (size * 0.14));
    glint *= light;
    float alpha = cover + (1.0 - cover) * max(shade, glint);
    return half4(half3(min(color, 1.0) * cover + float3(0.86, 0.94, 1.0) * glint * (1.0 - cover)), alpha);
}
"""
    }
}
