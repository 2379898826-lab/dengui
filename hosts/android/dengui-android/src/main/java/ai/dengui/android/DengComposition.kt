package ai.dengui.android

import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject

@Immutable
@ConsistentCopyVisibility
data class DengNode internal constructor(
  val kind: String, val slot: Int, val children: List<DengNode>,
  val gap: Int, val align: String, val below: Int, val grow: Boolean,
  val width: Int, val height: Int, val padX: Int, val padY: Int, val radius: Int,
  val background: Paint?, val border: Paint?, val typography: Typography?, val image: Asset?,
) {
  data class Paint(val light: Int, val dark: Int, val opacity: Int) {
    fun color(night: Boolean) =
      Color((if (night) dark else light) or 0xff000000.toInt()).copy(alpha = opacity / 100f)
  }
  data class Typography(val size: Int, val weight: Int, val line: Float, val tracking: Float,
                        val color: Paint?, val heading: Int)
  data class Asset(val src: String, val dark: String, val fit: String, val ratio: Float)

  companion object {
    private fun JSONObject.number(key: String, min: Int, max: Int): Int {
      val n = get(key) as Number
      return n.toInt().also { require(it in min..max && it.toDouble() == n.toDouble()) }
    }
    private fun JSONObject.paint(key: String) = optJSONObject(key)?.run {
      Paint(number("light", 0, 0xffffff), number("dark", 0, 0xffffff), number("opacity", 0, 100))
    }
    private fun JSONObject.asset(key: String) = getString(key).also {
      require(it.matches(Regex("[a-zA-Z0-9._/-]{1,512}")) && !it.startsWith('/') && ".." !in it && "//" !in it)
    }

    internal fun fromJson(json: JSONObject, items: List<DengUiItem>): DengNode {
      var next = 0
      var remaining = 512
      fun read(obj: JSONObject, depth: Int): DengNode = with(obj) {
        require(depth <= 32 && remaining-- > 0)
        val kind = getString("kind")
        val slot = number("slot", -1, 511)
        val nodes = getJSONArray("children")
        require(nodes.length() <= remaining)
        when (kind) {
          "row", "column", "overlay" -> require(slot == -1)
          "spacer" -> require(slot == -1 && nodes.length() == 0)
          "text", "image", "item" -> {
            require(nodes.length() == 0 && slot == next && slot < items.size)
            require(kind == "item" || items[slot] is DengUiItem.Row)
            next++
          }
          else -> error("Unknown composition node")
        }
        val type = optJSONObject("typography")?.run {
          Typography(number("size", 8, 256), number("weight", 100, 900),
            getDouble("line_height").also { require(it in 1.0..4.0) }.toFloat(),
            getDouble("tracking").also { require(it in -8.0..32.0) }.toFloat(),
            paint("color"), number("heading", 0, 6))
        }
        val image = optJSONObject("image")?.run {
          Asset(asset("src"), asset("dark"), getString("fit").also { require(it == "contain" || it == "cover") },
            getDouble("ratio").also { require(it in 0.05..20.0) }.toFloat())
        }
        require((kind == "text") == (type != null) && (kind == "image") == (image != null))
        val alignment = getString("align")
        require(alignment in setOf("start", "center", "end", "stretch"))
        DengNode(kind, slot, List(nodes.length()) { read(nodes.getJSONObject(it), depth + 1) },
          number("gap", 0, 512), alignment, number("below", 0, 8192), getBoolean("grow"),
          number("width", 0, 8192), number("height", 0, 8192), number("pad_x", 0, 512),
          number("pad_y", 0, 512), number("radius", 0, 512), paint("background"), paint("border"), type, image)
      }
      return read(json, 1).also { require(next == items.size) }
    }
  }
}

@Composable
private fun LocalImage(asset: DengNode.Asset, night: Boolean, alt: String, modifier: Modifier) {
  val assets = LocalContext.current.assets
  val path = if (night) asset.dark else asset.src
  val bitmap by produceState<ImageBitmap?>(null, assets, path) {
    value = withContext(Dispatchers.IO) {
      try {
        assets.open(path).use { BitmapFactory.decodeStream(it)?.asImageBitmap() }
      } catch (_: IOException) { null }
    }
  }
  val frame = modifier.fillMaxWidth().aspectRatio(asset.ratio)
  val current = bitmap
  if (current == null) Text(alt, frame)
  else Image(current, alt, frame, contentScale = if (asset.fit == "cover") ContentScale.Crop else ContentScale.Fit)
}

@Composable
internal fun DengComposition(
  n: DengNode, label: (Int) -> String, modifier: Modifier = Modifier,
  render: @Composable (Int) -> Unit,
) {
  val night = isSystemInDarkTheme()
  var box = modifier
  if (n.width > 0) box = box.width(n.width.dp)
  if (n.height > 0) box = box.height(n.height.dp)
  val shape = RoundedCornerShape(n.radius.dp)
  if (n.radius > 0) box = box.clip(shape)
  n.background?.let { box = box.background(it.color(night)) }
  n.border?.let { box = box.border(1.dp, it.color(night), shape) }
  box = box.padding(horizontal = n.padX.dp, vertical = n.padY.dp)
  when (n.kind) {
    "text" -> {
      val t = requireNotNull(n.typography)
      if (t.heading > 0) box = box.semantics { heading() }
      Text(label(n.slot), box, color = t.color?.color(night) ?: Color.Unspecified,
        fontSize = t.size.sp, fontWeight = FontWeight(t.weight),
        lineHeight = (t.size * t.line).sp, letterSpacing = t.tracking.sp)
    }
    "image" -> LocalImage(requireNotNull(n.image), night, label(n.slot), box)
    "item" -> Box(box) { render(n.slot) }
    "spacer" -> Spacer(box)
    "overlay" -> Box(box, contentAlignment = when (n.align) {
      "start" -> Alignment.TopStart
      "end" -> Alignment.BottomEnd
      else -> Alignment.Center
    }) {
      n.children.forEach { DengComposition(it, label, render = render) }
    }
    "column" -> NodeColumn(n, n.align, label, box, render)
    // A nested row with no growing children uses its intrinsic width.
    // This leaves room for siblings such as a trailing theme control.
    "row" -> BoxWithConstraints(box) {
      if (maxWidth < n.below.dp * LocalDensity.current.fontScale.coerceAtLeast(1f)) {
        NodeColumn(n, "stretch", label, Modifier.fillMaxWidth(), render)
      } else {
        Row(horizontalArrangement = Arrangement.spacedBy(n.gap.dp),
          verticalAlignment = when (n.align) {
            "center" -> Alignment.CenterVertically
            "end" -> Alignment.Bottom
            else -> Alignment.Top
          }) {
          n.children.forEach { child ->
            val cell = if (child.grow) Modifier.weight(1f) else Modifier
            DengComposition(child, label, cell, render)
          }
        }
      }
    }
  }
}

@Composable
private fun NodeColumn(n: DengNode, align: String, label: (Int) -> String, modifier: Modifier,
                       render: @Composable (Int) -> Unit) {
  Column(modifier, verticalArrangement = Arrangement.spacedBy(n.gap.dp), horizontalAlignment = when (align) {
    "center" -> Alignment.CenterHorizontally
    "end" -> Alignment.End
    else -> Alignment.Start
  }) {
    n.children.forEach { child ->
      val cell = if (align == "stretch" && child.width == 0) Modifier.fillMaxWidth() else Modifier
      DengComposition(child, label, cell, render)
    }
  }
}
