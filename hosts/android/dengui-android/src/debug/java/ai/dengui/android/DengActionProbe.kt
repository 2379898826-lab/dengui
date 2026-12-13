package ai.dengui.android

/** Monotonic count of action requests accepted by the debug Compose host. */
val debugActionRequests: Int get() = dengActionRequests

/** Last committed root presentation, including host-owned modal state. */
val debugPresentation: Pair<String?, Boolean>? get() = dengPresentation

/** Called only before mounting the capture application's first screen. */
fun debugSetReducedMotion(reduced: Boolean) { dengCaptureReduceMotion = reduced }

/** Read back values consumed by the composition, including any device overrides. */
val debugViewPreferences: Map<String, Any>
  get() = checkNotNull(dengCaptureViewport).let {
    mapOf("font_scale" to it.fontScale, "reduce_motion" to it.reduceMotion, "locale" to it.locale, "rtl" to it.rtl)
  }
