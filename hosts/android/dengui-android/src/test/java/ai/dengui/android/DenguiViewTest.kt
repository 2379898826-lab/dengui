package ai.dengui.android

import androidx.lifecycle.Lifecycle
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DenguiViewTest {
  private val frame = ViewportFacts(
    width = 1200, height = 1600, density = 2f, fontScale = 1.5f, dark = true, reduceMotion = true,
    locale = "ar", top = 88, bottom = 40, left = 0, right = 50, rtl = true, keyboard = 472,
  )

  @Test fun convertsInsetsToLogicalUnitsAndReportsTheUserPreferences() {
    val facts = frame.json("active", 1234)
    assertEquals(600.0, facts.getDouble("viewport_width"), 0.0)
    assertEquals(800.0, facts.getDouble("viewport_height"), 0.0)
    assertEquals(44.0, facts.getDouble("safe_area_top"), 0.0)
    assertEquals(25.0, facts.getDouble("safe_area_leading"), 0.0)
    assertEquals(0.0, facts.getDouble("safe_area_trailing"), 0.0)
    assertEquals(236.0, facts.getDouble("keyboard_bottom_inset"), 0.0)
    assertEquals(1.5, facts.getDouble("font_scale"), 0.0)
    assertEquals("dark", facts.getString("color_scheme"))
    assertTrue(facts.getBoolean("reduce_motion"))
    assertTrue(facts.getBoolean("keyboard_visible"))
    assertEquals("compact", facts.getString("horizontal_size_class"))
    assertEquals("regular", facts.getString("vertical_size_class"))
    assertEquals(1234L, facts.getLong("now_ms"))
    val wide = frame.copy(width = 1300, height = 850, keyboard = 0, rtl = false).json("active", 0)
    assertFalse(wide.getBoolean("keyboard_visible"))
    assertEquals(25.0, wide.getDouble("safe_area_trailing"), 0.0)
    assertEquals("regular", wide.getString("horizontal_size_class"))
    assertEquals("compact", wide.getString("vertical_size_class"))
  }

  @Test fun noEnvironmentLoopOnRecompositionAndLifecycleReattachment() {
    val calls = mutableListOf<JSONObject>()
    val host = EnvironmentPublisher { calls.add(it) }
    host.phase(Lifecycle.State.RESUMED)
    assertTrue(calls.isEmpty())
    host.update(frame)
    repeat(50) { host.update(frame.copy()) }
    host.phase(Lifecycle.State.RESUMED)
    host.phase(Lifecycle.State.STARTED)
    host.phase(Lifecycle.State.CREATED)
    host.phase(Lifecycle.State.DESTROYED)
    host.phase(Lifecycle.State.RESUMED)
    host.update(frame.copy(reduceMotion = false))
    assertEquals(listOf("active", "inactive", "background", "active", "active"),
      calls.map { it.getString("lifecycle") })
    assertFalse(calls.last().getBoolean("reduce_motion"))
  }
}
