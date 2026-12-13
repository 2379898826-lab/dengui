package ai.dengui.android

import android.view.FrameMetrics
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assert.assertThrows
import org.junit.Test

class DengFrameTraceTest {
  @Test fun boundedSamplesKeepStagesAlignedAndTrackBothLosses() {
    val buffer = DengFrameBuffer(2)
    buffer.record(100_000_000L, 2) { it * 1_000_000L }
    buffer.record(200_000_000L, 0) { if (it >= 12) -1L else 100_000L }
    buffer.record(300_000_000L, 3) { error("Read past capacity") }
    val report = buffer.report()
    val frames = report.getJSONArray("frames")
    val phases = report.getJSONObject("phases")
    assertEquals(2, frames.length())
    assertEquals(1, report.getInt("overflow"))
    assertEquals(5, report.getInt("dropped"))
    assertEquals(100.0, frames.getJSONArray(0).getDouble(0), 0.0)
    assertEquals(FrameMetrics.TOTAL_DURATION, frames.getJSONArray(0).getInt(1))
    assertEquals(FrameMetrics.LAYOUT_MEASURE_DURATION, frames.getJSONArray(0).getInt(2))
    assertEquals(FrameMetrics.DRAW_DURATION, frames.getJSONArray(0).getInt(3))
    assertEquals(FrameMetrics.DEADLINE, frames.getJSONArray(0).getInt(4))
    assertEquals(-1.0, frames.getJSONArray(1).getDouble(4), 0.0)
    val mapping = mapOf("gpu" to FrameMetrics.GPU_DURATION, "issue" to FrameMetrics.COMMAND_ISSUE_DURATION,
      "sync" to FrameMetrics.SYNC_DURATION, "swap" to FrameMetrics.SWAP_BUFFERS_DURATION,
      "delay" to FrameMetrics.UNKNOWN_DELAY_DURATION, "input" to FrameMetrics.INPUT_HANDLING_DURATION,
      "animation" to FrameMetrics.ANIMATION_DURATION)
    for ((key, code) in mapping) {
      val column = phases.getJSONArray(key)
      assertEquals(2, column.length())
      assertEquals(code, column.getInt(0))
      if (key == "gpu") assertTrue(column.isNull(1)) else assertEquals(0.1, column.getDouble(1), 0.0)
    }
    frames.put("outside mutation")
    assertEquals(2, buffer.report().getJSONArray("frames").length())
  }

  @Test fun capacityBoundsApplyBeforeAllocation() {
    for (bad in listOf(-1, 0, 65537, Int.MAX_VALUE)) {
      assertThrows(IllegalArgumentException::class.java) { DengFrameBuffer(bad) }
    }
  }
}
