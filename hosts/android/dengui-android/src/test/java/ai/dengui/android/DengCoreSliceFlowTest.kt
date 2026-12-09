package ai.dengui.android

import android.content.ContextWrapper
import android.content.SharedPreferences
import android.content.pm.ApplicationInfo
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.lang.ref.WeakReference

private class SliceFlowTestPrefs : SharedPreferences {
  override fun getAll(): MutableMap<String, *> = mutableMapOf<String, Any?>()
  override fun getString(key: String?, defValue: String?): String? = defValue
  override fun getStringSet(key: String?, defValues: MutableSet<String>?): MutableSet<String>? = defValues
  override fun getInt(key: String?, defValue: Int): Int = defValue
  override fun getLong(key: String?, defValue: Long): Long = defValue
  override fun getFloat(key: String?, defValue: Float): Float = defValue
  override fun getBoolean(key: String?, defValue: Boolean): Boolean = defValue
  override fun contains(key: String?): Boolean = false
  override fun registerOnSharedPreferenceChangeListener(listener: SharedPreferences.OnSharedPreferenceChangeListener?) {}
  override fun unregisterOnSharedPreferenceChangeListener(listener: SharedPreferences.OnSharedPreferenceChangeListener?) {}
  override fun edit(): SharedPreferences.Editor = object : SharedPreferences.Editor {
    override fun putString(key: String?, value: String?) = this
    override fun putStringSet(key: String?, values: MutableSet<String>?) = this
    override fun putInt(key: String?, value: Int) = this
    override fun putLong(key: String?, value: Long) = this
    override fun putFloat(key: String?, value: Float) = this
    override fun putBoolean(key: String?, value: Boolean) = this
    override fun remove(key: String?) = this
    override fun clear() = this
    override fun commit(): Boolean = true
    override fun apply() {}
  }
}

private class SliceFlowTestContext : ContextWrapper(null) {
  private val prefs = SliceFlowTestPrefs()
  override fun getApplicationContext() = this
  override fun getSharedPreferences(name: String?, mode: Int): SharedPreferences = prefs
  override fun getDatabasePath(name: String?): File = File(System.getProperty("java.io.tmpdir"), name ?: "slice.sqlite")
  override fun getApplicationInfo(): ApplicationInfo = ApplicationInfo()
}

class DengCoreSliceFlowTest {
  private fun newCore(): DengCore<String> = DengCore(
    initial = "init",
    decodeViewModel = { obj -> obj.optString("title", "init") },
    effectRuntime = EffectRuntime(SliceFlowTestContext()),
  )

  private fun awaitGcCleanup(condition: () -> Boolean) {
    repeat(30) {
      if (condition()) return
      System.gc()
      System.runFinalization()
      Thread.sleep(20)
    }
    assertTrue("expected dead sliceFlow observers to be reclaimed after GC", condition())
  }

  @Test
  fun retainedSliceFlowReceivesUpdatesAndDetachesAfterReferenceDropped() {
    val core = newCore()
    var retained: kotlinx.coroutines.flow.StateFlow<String>? =
      core.sliceFlow("route", "home") { obj -> obj.getString("screen") }
    val weakFlow = WeakReference(retained)

    assertEquals(1, core.activeTypedSliceObserverCount("route"))
    assertEquals("home", retained!!.value)

    core.applyStepJson("""{"rev":1,"changed":false,"slices":{"route":{"screen":"inbox"}},"effects":[]}""")
    assertEquals("inbox", retained.value)
    assertEquals(1, core.activeTypedSliceObserverCount("route"))

    retained = null
    awaitGcCleanup {
      weakFlow.get() == null && core.activeTypedSliceObserverCount("route") == 0
    }
  }

  @Test
  fun repeatedSliceFlowCallsDoNotLeakObserversAcrossScreens() {
    val core = newCore()
    val kept = core.sliceFlow("inbox", 0) { obj -> obj.getInt("unread") }

    // Simulate 50 screen recreations / unremembered recompositions creating transient flows.
    repeat(50) { idx ->
      val transient = core.sliceFlow("inbox", 0) { obj -> obj.getInt("unread") + idx }
      assertEquals(0, transient.value)
    }

    // Trigger GC and apply a step update so dead WeakReferences are pruned during dispatch too.
    awaitGcCleanup {
      core.applyStepJson("""{"rev":1,"changed":false,"slices":{"inbox":{"unread":7}},"effects":[]}""")
      core.activeTypedSliceObserverCount("inbox") == 1
    }
    assertEquals(7, kept.value)
  }

  @Test
  fun activeCollectionKeepsObserverAliveUntilJobCancelled() = runBlocking {
    val core = newCore()
    val seen = mutableListOf<String>()

    // Note: caller does not store the returned StateFlow in a local variable;
    // only the active collect coroutine holds it until cancellation.
    var job: Job? = launch(Dispatchers.Unconfined, start = CoroutineStart.UNDISPATCHED) {
      core.sliceFlow("chat", "empty") { obj -> obj.getString("draft") }
        .collect { seen.add(it) }
    }

    System.gc()
    core.applyStepJson("""{"rev":1,"changed":false,"slices":{"chat":{"draft":"hello"}},"effects":[]}""")
    assertEquals(listOf("empty", "hello"), seen)
    assertEquals(1, core.activeTypedSliceObserverCount("chat"))

    job?.cancel()
    job = null
    awaitGcCleanup { core.activeTypedSliceObserverCount("chat") == 0 }
  }

  @Test
  fun closeClearsTypedSliceObservers() {
    val core = newCore()
    val kept = core.sliceFlow("me", "a") { obj -> obj.optString("name", "a") }
    assertEquals(1, core.activeTypedSliceObserverCount("me"))
    core.close()
    assertEquals(0, core.activeTypedSliceObserverCount("me"))
    assertEquals("a", kept.value)
  }
}
