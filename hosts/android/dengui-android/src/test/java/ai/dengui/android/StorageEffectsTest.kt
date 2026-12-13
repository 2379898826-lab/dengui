package ai.dengui.android

import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertTrue
import org.junit.Test

class StorageEffectsTest {
  private val request = JSONObject().put("key", "draft").put("value", "hello 🌙")

  @Test
  fun preservesOrderOffTheCallerThread() = runBlocking {
    val caller = Thread.currentThread()
    val records = mutableMapOf<String, String>()
    val storage = StorageEffects(
      read = { key ->
        assertNotSame(caller, Thread.currentThread())
        records[key]
      },
      commit = { key, value ->
        assertNotSame(caller, Thread.currentThread())
        if (value == null) records.remove(key) else records[key] = value
        true
      },
    )
    val save = async(start = CoroutineStart.UNDISPATCHED) { storage.set(request) }
    val read = async(start = CoroutineStart.UNDISPATCHED) { storage.get(request) }
    val remove = async(start = CoroutineStart.UNDISPATCHED) { storage.remove(request) }
    val last = storage.get(request)
    assertTrue(save.await().getBoolean("ok"))
    assertEquals("hello 🌙", read.await().getString("value"))
    assertTrue(remove.await().getBoolean("ok"))
    assertTrue(last.getBoolean("ok"))
    assertFalse(last.getBoolean("found"))
    assertTrue(last.isNull("value"))
  }

  @Test
  fun reportsFailedWritesAndRemovalsWithoutIncludingTheRecord() = runBlocking {
    val storage = StorageEffects(read = { null }, commit = { _, _ -> false })
    for (response in listOf(storage.set(request), storage.remove(request))) {
      assertFalse(response.getBoolean("ok"))
      assertEquals("storage commit failed", response.getString("error"))
    }
  }

  @Test
  fun rejectsIncompleteRequestsBeforeTouchingPreferences() = runBlocking {
    val storage = StorageEffects(
      read = { error("unexpected read") },
      commit = { _, _ -> error("unexpected write") },
    )
    assertFalse(storage.set(JSONObject().put("key", "draft")).getBoolean("ok"))
    assertFalse(storage.get(JSONObject()).getBoolean("ok"))
    assertFalse(storage.remove(JSONObject()).getBoolean("ok"))
  }
}
