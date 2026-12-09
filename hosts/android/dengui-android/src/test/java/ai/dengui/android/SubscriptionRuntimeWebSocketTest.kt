package ai.dengui.android

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.BufferedInputStream
import java.io.ByteArrayOutputStream
import java.net.InetAddress
import java.net.ServerSocket
import java.nio.charset.StandardCharsets
import java.security.MessageDigest
import java.util.Base64
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

class SubscriptionRuntimeWebSocketTest {
  @Test
  fun parseWebSocketTextHandlesArraysObjectsScalarsAndPlainText() {
    val phoenix = parseWebSocketText("""[null,"1","room:lobby","phx_reply",{"status":"ok"}]""")
    assertTrue("expected JSONArray, got $phoenix", phoenix is JSONArray)
    val arr = phoenix as JSONArray
    assertEquals(5, arr.length())
    assertTrue(arr.isNull(0))
    assertEquals("1", arr.getString(1))
    assertEquals("room:lobby", arr.getString(2))
    assertEquals("phx_reply", arr.getString(3))
    assertEquals("ok", arr.getJSONObject(4).getString("status"))

    val paddedArr = parseWebSocketText("  \n [1, \"a\", [true, null]] \t ")
    assertTrue(paddedArr is JSONArray)
    assertEquals(3, (paddedArr as JSONArray).length())

    val obj = parseWebSocketText("""{"type":"msg","body":"hi"}""")
    assertTrue(obj is JSONObject)
    assertEquals("msg", (obj as JSONObject).getString("type"))
    assertEquals("hi", obj.getString("body"))

    assertEquals("quoted", parseWebSocketText("\"quoted\""))
    assertEquals(42, parseWebSocketText("42"))
    assertEquals(true, parseWebSocketText("true"))
    assertEquals(false, parseWebSocketText("false"))
    assertEquals(JSONObject.NULL, parseWebSocketText("null"))

    val plainSamples = listOf(
      "hello",
      "hello world",
      "",
      "   ",
      "01",
      "[1, 2] trailing",
      """{"a":1} trailing""",
      """{"broken":""",
      """[1, 2""",
    )
    for (raw in plainSamples) {
      val wrapped = parseWebSocketText(raw)
      assertTrue("expected fallback JSONObject for '$raw'", wrapped is JSONObject)
      val wrappedObj = wrapped as JSONObject
      assertEquals("text", wrappedObj.getString("type"))
      assertEquals(raw, wrappedObj.getString("body"))
    }
  }

  @Test
  fun serializeJsonValueMatchesWireJsonShapes() {
    assertEquals("null", serializeJsonValue(null))
    assertEquals("null", serializeJsonValue(JSONObject.NULL))
    assertEquals("null", serializeJsonValue(Double.NaN))
    assertEquals("[1,\"two\",true]", serializeJsonValue(JSONArray().put(1).put("two").put(true)))
    assertEquals("""{"ok":true}""", serializeJsonValue(JSONObject().put("ok", true)))
    assertEquals("\"hello\\nworld\"", serializeJsonValue("hello\nworld"))
    assertEquals("42", serializeJsonValue(42))
    assertEquals("true", serializeJsonValue(true))
  }

  @Test
  fun liveWebSocketEmitsJsonArraysObjectsAndTextFallback() {
    val server = ServerSocket(0, 1, InetAddress.getByName("127.0.0.1"))
    val port = server.localPort
    val serverDone = CountDownLatch(1)

    val serverThread = thread(start = true) {
      try {
        server.accept().use { client ->
          val input = BufferedInputStream(client.getInputStream())
          val headerBytes = ByteArrayOutputStream()
          val tail = ByteArray(4)
          var tailLen = 0
          while (true) {
            val b = input.read()
            if (b == -1) break
            headerBytes.write(b)
            if (tailLen < 4) {
              tail[tailLen++] = b.toByte()
            } else {
              tail[0] = tail[1]
              tail[1] = tail[2]
              tail[2] = tail[3]
              tail[3] = b.toByte()
            }
            if (tailLen == 4 && tail[0] == '\r'.code.toByte() && tail[1] == '\n'.code.toByte() &&
              tail[2] == '\r'.code.toByte() && tail[3] == '\n'.code.toByte()
            ) {
              break
            }
          }
          val req = headerBytes.toString(StandardCharsets.UTF_8.name())
          val wsKey = req.lines()
            .firstOrNull { it.lowercase().startsWith("sec-websocket-key:") }
            ?.substringAfter(":")
            ?.trim()
            ?: ""
          val sha1 = MessageDigest.getInstance("SHA-1")
            .digest((wsKey + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").toByteArray(StandardCharsets.UTF_8))
          val accept = Base64.getEncoder().encodeToString(sha1)
          val out = client.getOutputStream()
          val handshake = (
            "HTTP/1.1 101 Switching Protocols\r\n" +
              "Upgrade: websocket\r\n" +
              "Connection: Upgrade\r\n" +
              "Sec-WebSocket-Accept: $accept\r\n\r\n"
            ).toByteArray(StandardCharsets.UTF_8)
          out.write(handshake)
          out.flush()

          fun sendTextFrame(payload: String) {
            val bytes = payload.toByteArray(StandardCharsets.UTF_8)
            out.write(0x81)
            if (bytes.size < 126) {
              out.write(bytes.size)
            } else {
              out.write(126)
              out.write((bytes.size shr 8) and 0xFF)
              out.write(bytes.size and 0xFF)
            }
            out.write(bytes)
            out.flush()
          }

          sendTextFrame("""[null,"1","user:1","phx_reply",{"status":"ok","response":{}}]""")
          sendTextFrame("""{"type":"pong","seq":2}""")
          sendTextFrame("plain text frame")
          Thread.sleep(200)
        }
      } finally {
        server.close()
        serverDone.countDown()
      }
    }

    val received = CopyOnWriteArrayList<Any>()
    val gotThreeMessages = CountDownLatch(4) // open + 3 frames
    val runtime = SubscriptionRuntime()
    val ops = JSONArray().put(
      JSONObject()
        .put("op", "start")
        .put("id", 7)
        .put("key", "ws:test")
        .put("kind", "ws")
        .put("payload", JSONObject().put("url", "ws://127.0.0.1:$port/socket")),
    )

    runtime.apply(ops) { subId, payload ->
      assertEquals(7, subId)
      received.add(payload)
      gotThreeMessages.countDown()
    }

    try {
      assertTrue("timed out waiting for WebSocket frames: $received", gotThreeMessages.await(5, TimeUnit.SECONDS))
      assertTrue(received[0] is JSONObject)
      assertEquals("open", (received[0] as JSONObject).getString("type"))

      assertTrue("expected JSONArray for Phoenix frame, got ${received[1]}", received[1] is JSONArray)
      val phoenixFrame = received[1] as JSONArray
      assertEquals("user:1", phoenixFrame.getString(2))
      assertEquals("phx_reply", phoenixFrame.getString(3))
      assertEquals("ok", phoenixFrame.getJSONObject(4).getString("status"))

      assertTrue(received[2] is JSONObject)
      assertEquals("pong", (received[2] as JSONObject).getString("type"))
      assertEquals(2, (received[2] as JSONObject).getInt("seq"))

      assertTrue(received[3] is JSONObject)
      assertEquals("text", (received[3] as JSONObject).getString("type"))
      assertEquals("plain text frame", (received[3] as JSONObject).getString("body"))
    } finally {
      runtime.stopAll()
      serverDone.await(2, TimeUnit.SECONDS)
      serverThread.join(2000)
    }
  }
}
