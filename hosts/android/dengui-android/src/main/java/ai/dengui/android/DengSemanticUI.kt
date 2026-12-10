package ai.dengui.android

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ExitToApp
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Build
import androidx.compose.material.icons.rounded.ChatBubble
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CenterAlignedTopAppBar
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import org.json.JSONArray
import org.json.JSONObject

sealed interface DengUiText {
  data class Literal(val text: String) : DengUiText
  data class Key(val key: String, val args: Map<String, String>) : DengUiText

  fun resolve(resolver: (String, Map<String, String>) -> String): String = when (this) {
    is Literal -> text
    is Key -> resolver(key, args)
  }

  companion object {
    fun fromJson(obj: JSONObject): DengUiText = when (obj.optString("kind")) {
      "literal" -> Literal(obj.optString("text", ""))
      "key" -> {
        val key = obj.optString("key", "")
        val argsObj = obj.optJSONObject("args")
        val args = LinkedHashMap<String, String>()
        if (argsObj != null) {
          val keys = argsObj.keys()
          while (keys.hasNext()) {
            val k = keys.next()
            args[k] = argsObj.optString(k, "")
          }
        }
        Key(key, args)
      }
      else -> Literal("")
    }
  }
}

enum class DengUiTone(val wire: String) {
  Default("default"),
  Secondary("secondary"),
  Accent("accent"),
  Destructive("destructive"),
  Positive("positive"),
  Warning("warning");

  companion object {
    fun fromWire(wire: String): DengUiTone =
      entries.firstOrNull { it.wire == wire } ?: Default
  }
}

enum class DengUiIcon(val wire: String) {
  Sparkles("sparkles"),
  Person("person"),
  Globe("globe"),
  Buildings("buildings"),
  Chat("chat"),
  Wrench("wrench"),
  SignOut("sign_out"),
  Search("search"),
  Check("check"),
  Refresh("refresh"),
  Info("info"),
  Warning("warning"),
  Shield("shield"),
  Clock("clock");

  fun toImageVector(): ImageVector = when (this) {
    Sparkles -> Icons.Rounded.AutoAwesome
    Person -> Icons.Rounded.Person
    Globe -> Icons.Rounded.Public
    Buildings -> Icons.Rounded.Apartment
    Chat -> Icons.Rounded.ChatBubble
    Wrench -> Icons.Rounded.Build
    SignOut -> Icons.AutoMirrored.Rounded.ExitToApp
    Search -> Icons.Rounded.Search
    Check -> Icons.Rounded.CheckCircle
    Refresh -> Icons.Rounded.Refresh
    Info -> Icons.Rounded.Info
    Warning -> Icons.Rounded.WarningAmber
    Shield -> Icons.Rounded.Shield
    Clock -> Icons.Rounded.Schedule
  }

  companion object {
    fun fromWire(wire: String): DengUiIcon? = entries.firstOrNull { it.wire == wire }
  }
}

enum class DengUiTitleMode(val wire: String) {
  Large("large"),
  Inline("inline");

  companion object {
    fun fromWire(wire: String): DengUiTitleMode =
      entries.firstOrNull { it.wire == wire } ?: Large
  }
}

sealed interface DengUiAccessory {
  data object Empty : DengUiAccessory
  data object Chevron : DengUiAccessory
  data object Checkmark : DengUiAccessory
  data class Badge(val text: DengUiText) : DengUiAccessory

  companion object {
    fun fromJson(obj: JSONObject?): DengUiAccessory = when (obj?.optString("kind")) {
      "chevron" -> Chevron
      "checkmark" -> Checkmark
      "badge" -> {
        val raw = obj.optJSONObject("text")
        if (raw != null) Badge(DengUiText.fromJson(raw)) else Empty
      }
      else -> Empty
    }
  }
}

enum class DengUiButtonRole(val wire: String) {
  Primary("primary"),
  Secondary("secondary"),
  Destructive("destructive"),
  Plain("plain");

  companion object {
    fun fromWire(wire: String): DengUiButtonRole =
      entries.firstOrNull { it.wire == wire } ?: Secondary
  }
}

enum class DengUiPickerStyle(val wire: String) {
  Segmented("segmented"),
  Menu("menu");

  companion object {
    fun fromWire(wire: String): DengUiPickerStyle =
      entries.firstOrNull { it.wire == wire } ?: Segmented
  }
}

@Immutable
data class DengUiConfirm(
  val title: DengUiText,
  val body: DengUiText?,
  val confirmLabel: DengUiText,
  val cancelLabel: DengUiText?,
  val destructive: Boolean,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiConfirm = DengUiConfirm(
      title = DengUiText.fromJson(obj.getJSONObject("title")),
      body = obj.optJSONObject("body")?.let { DengUiText.fromJson(it) },
      confirmLabel = DengUiText.fromJson(obj.getJSONObject("confirm_label")),
      cancelLabel = obj.optJSONObject("cancel_label")?.let { DengUiText.fromJson(it) },
      destructive = obj.optBoolean("destructive", true),
    )
  }
}

@Immutable
data class DengUiAction(
  val eventJson: JSONObject?,
  val openSheet: String?,
  val dismissSheet: Boolean,
  val confirm: DengUiConfirm?,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiAction = DengUiAction(
      eventJson = obj.optJSONObject("event_json"),
      openSheet = obj.optString("open_sheet").takeIf { !obj.isNull("open_sheet") && it.isNotEmpty() },
      dismissSheet = obj.optBoolean("dismiss_sheet", false),
      confirm = obj.optJSONObject("confirm")?.let { DengUiConfirm.fromJson(it) },
    )
  }
}

@Immutable
data class DengUiButton(
  val id: String,
  val label: DengUiText,
  val icon: DengUiIcon?,
  val role: DengUiButtonRole,
  val disabled: Boolean,
  val action: DengUiAction,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiButton = DengUiButton(
      id = obj.optString("id", ""),
      label = DengUiText.fromJson(obj.getJSONObject("label")),
      icon = if (obj.isNull("icon")) null else DengUiIcon.fromWire(obj.optString("icon", "")),
      role = DengUiButtonRole.fromWire(obj.optString("role", "secondary")),
      disabled = obj.optBoolean("disabled", false),
      action = DengUiAction.fromJson(obj.getJSONObject("action")),
    )
  }
}

@Immutable
data class DengUiBanner(
  val id: String,
  val text: DengUiText,
  val tone: DengUiTone,
  val icon: DengUiIcon?,
  val retryAction: DengUiAction?,
  val retryLabel: DengUiText?,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiBanner = DengUiBanner(
      id = obj.optString("id", ""),
      text = DengUiText.fromJson(obj.getJSONObject("text")),
      tone = DengUiTone.fromWire(obj.optString("tone", "default")),
      icon = if (obj.isNull("icon")) null else DengUiIcon.fromWire(obj.optString("icon", "")),
      retryAction = obj.optJSONObject("retry_action")?.let { DengUiAction.fromJson(it) },
      retryLabel = obj.optJSONObject("retry_label")?.let { DengUiText.fromJson(it) },
    )
  }
}

@Immutable
data class DengUiMetric(
  val label: DengUiText,
  val value: DengUiText,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiMetric = DengUiMetric(
      label = DengUiText.fromJson(obj.getJSONObject("label")),
      value = DengUiText.fromJson(obj.getJSONObject("value")),
    )
  }
}

@Immutable
data class DengUiOption(
  val value: String,
  val label: DengUiText,
  val action: DengUiAction,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiOption = DengUiOption(
      value = obj.optString("value", ""),
      label = DengUiText.fromJson(obj.getJSONObject("label")),
      action = DengUiAction.fromJson(obj.getJSONObject("action")),
    )
  }
}

@Immutable
data class DengUiHeroItem(
  val id: String,
  val title: DengUiText,
  val subtitle: DengUiText?,
  val monoDetail: String?,
  val avatarSeed: String?,
  val icon: DengUiIcon?,
  val primaryAction: DengUiButton?,
  val secondaryAction: DengUiButton?,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiHeroItem = DengUiHeroItem(
      id = obj.optString("id", ""),
      title = DengUiText.fromJson(obj.getJSONObject("title")),
      subtitle = obj.optJSONObject("subtitle")?.let { DengUiText.fromJson(it) },
      monoDetail = obj.optString("mono_detail").takeIf { !obj.isNull("mono_detail") && it.isNotEmpty() },
      avatarSeed = obj.optString("avatar_seed").takeIf { !obj.isNull("avatar_seed") && it.isNotEmpty() },
      icon = if (obj.isNull("icon")) null else DengUiIcon.fromWire(obj.optString("icon", "")),
      primaryAction = obj.optJSONObject("primary_action")?.let { DengUiButton.fromJson(it) },
      secondaryAction = obj.optJSONObject("secondary_action")?.let { DengUiButton.fromJson(it) },
    )
  }
}

sealed interface DengUiItem {
  data class Hero(val hero: DengUiHeroItem) : DengUiItem
  data class Row(
    val id: String,
    val title: DengUiText,
    val subtitle: DengUiText?,
    val value: DengUiText?,
    val icon: DengUiIcon?,
    val avatarSeed: String?,
    val tone: DengUiTone,
  ) : DengUiItem

  data class ActionRow(
    val id: String,
    val title: DengUiText,
    val subtitle: DengUiText?,
    val value: DengUiText?,
    val icon: DengUiIcon?,
    val avatarSeed: String?,
    val tone: DengUiTone,
    val accessory: DengUiAccessory,
    val disabled: Boolean,
    val action: DengUiAction,
  ) : DengUiItem

  data class Toggle(
    val id: String,
    val title: DengUiText,
    val subtitle: DengUiText?,
    val checked: Boolean,
    val action: DengUiAction,
  ) : DengUiItem

  data class Picker(
    val id: String,
    val title: DengUiText,
    val style: DengUiPickerStyle,
    val selected: String,
    val options: List<DengUiOption>,
  ) : DengUiItem

  data class Banner(val banner: DengUiBanner) : DengUiItem
  data class MetricStrip(val id: String, val items: List<DengUiMetric>) : DengUiItem
  data class Button(val button: DengUiButton) : DengUiItem
  data class EmptyState(
    val id: String,
    val title: DengUiText,
    val body: DengUiText,
    val icon: DengUiIcon?,
    val action: DengUiButton?,
  ) : DengUiItem

  data object Divider : DengUiItem

  companion object {
    fun fromJson(obj: JSONObject): DengUiItem = when (val kind = obj.optString("kind")) {
      "hero" -> Hero(DengUiHeroItem.fromJson(obj.getJSONObject("hero")))
      "row" -> Row(
        id = obj.optString("id", ""),
        title = DengUiText.fromJson(obj.getJSONObject("title")),
        subtitle = obj.optJSONObject("subtitle")?.let { DengUiText.fromJson(it) },
        value = obj.optJSONObject("value")?.let { DengUiText.fromJson(it) },
        icon = if (obj.isNull("icon")) null else DengUiIcon.fromWire(obj.optString("icon", "")),
        avatarSeed = obj.optString("avatar_seed").takeIf { !obj.isNull("avatar_seed") && it.isNotEmpty() },
        tone = DengUiTone.fromWire(obj.optString("tone", "default")),
      )
      "action_row" -> ActionRow(
        id = obj.optString("id", ""),
        title = DengUiText.fromJson(obj.getJSONObject("title")),
        subtitle = obj.optJSONObject("subtitle")?.let { DengUiText.fromJson(it) },
        value = obj.optJSONObject("value")?.let { DengUiText.fromJson(it) },
        icon = if (obj.isNull("icon")) null else DengUiIcon.fromWire(obj.optString("icon", "")),
        avatarSeed = obj.optString("avatar_seed").takeIf { !obj.isNull("avatar_seed") && it.isNotEmpty() },
        tone = DengUiTone.fromWire(obj.optString("tone", "default")),
        accessory = DengUiAccessory.fromJson(obj.optJSONObject("accessory")),
        disabled = obj.optBoolean("disabled", false),
        action = DengUiAction.fromJson(obj.getJSONObject("action")),
      )
      "toggle" -> Toggle(
        id = obj.optString("id", ""),
        title = DengUiText.fromJson(obj.getJSONObject("title")),
        subtitle = obj.optJSONObject("subtitle")?.let { DengUiText.fromJson(it) },
        checked = obj.optBoolean("checked", false),
        action = DengUiAction.fromJson(obj.getJSONObject("action")),
      )
      "picker" -> Picker(
        id = obj.optString("id", ""),
        title = DengUiText.fromJson(obj.getJSONObject("title")),
        style = DengUiPickerStyle.fromWire(obj.optString("style", "segmented")),
        selected = obj.optString("selected", ""),
        options = obj.optJSONArray("options").toList { DengUiOption.fromJson(it) },
      )
      "banner" -> Banner(DengUiBanner.fromJson(obj.getJSONObject("banner")))
      "metric_strip" -> MetricStrip(
        id = obj.optString("id", ""),
        items = obj.optJSONArray("items").toList { DengUiMetric.fromJson(it) },
      )
      "button" -> Button(DengUiButton.fromJson(obj.getJSONObject("button")))
      "empty_state" -> EmptyState(
        id = obj.optString("id", ""),
        title = DengUiText.fromJson(obj.getJSONObject("title")),
        body = DengUiText.fromJson(obj.getJSONObject("body")),
        icon = if (obj.isNull("icon")) null else DengUiIcon.fromWire(obj.optString("icon", "")),
        action = obj.optJSONObject("action")?.let { DengUiButton.fromJson(it) },
      )
      "divider" -> Divider
      else -> throw IllegalArgumentException("Unknown UiItem.kind: $kind")
    }
  }
}

@Immutable
data class DengUiSection(
  val id: String,
  val header: DengUiText?,
  val footer: DengUiText?,
  val items: List<DengUiItem>,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiSection = DengUiSection(
      id = obj.optString("id", ""),
      header = obj.optJSONObject("header")?.let { DengUiText.fromJson(it) },
      footer = obj.optJSONObject("footer")?.let { DengUiText.fromJson(it) },
      items = obj.optJSONArray("items").toList { DengUiItem.fromJson(it) },
    )
  }
}

@Immutable
data class DengUiSheet(
  val id: String,
  val title: DengUiText,
  val sections: List<DengUiSection>,
) {
  companion object {
    fun fromJson(obj: JSONObject): DengUiSheet = DengUiSheet(
      id = obj.optString("id", ""),
      title = DengUiText.fromJson(obj.getJSONObject("title")),
      sections = obj.optJSONArray("sections").toList { DengUiSection.fromJson(it) },
    )
  }
}

@Immutable
data class DengUiScreen(
  val id: String,
  val title: DengUiText,
  val titleMode: DengUiTitleMode,
  val sections: List<DengUiSection>,
  val sheets: List<DengUiSheet>,
) {
  companion object {
    val Empty = DengUiScreen(
      id = "",
      title = DengUiText.Literal(""),
      titleMode = DengUiTitleMode.Large,
      sections = emptyList(),
      sheets = emptyList(),
    )

    fun fromJson(obj: JSONObject): DengUiScreen = DengUiScreen(
      id = obj.optString("id", ""),
      title = DengUiText.fromJson(obj.getJSONObject("title")),
      titleMode = DengUiTitleMode.fromWire(obj.optString("title_mode", "large")),
      sections = obj.optJSONArray("sections").toList { DengUiSection.fromJson(it) },
      sheets = obj.optJSONArray("sheets").toList { DengUiSheet.fromJson(it) },
    )
  }
}

private inline fun <T> JSONArray?.toList(map: (JSONObject) -> T): List<T> {
  if (this == null) return emptyList()
  val out = ArrayList<T>(length())
  for (i in 0 until length()) {
    val item = optJSONObject(i)
    if (item != null) out.add(map(item))
  }
  return out
}

@Composable
private fun DengUiTone.color(): Color = when (this) {
  DengUiTone.Default -> MaterialTheme.colorScheme.onSurface
  DengUiTone.Secondary -> MaterialTheme.colorScheme.onSurfaceVariant
  DengUiTone.Accent -> MaterialTheme.colorScheme.primary
  DengUiTone.Destructive -> MaterialTheme.colorScheme.error
  DengUiTone.Positive -> Color(0xFF1E8E5A)
  DengUiTone.Warning -> Color(0xFFD97706)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DengSemanticScreen(
  screen: DengUiScreen,
  resolveText: (String, Map<String, String>) -> String,
  dispatch: (JSONObject) -> Unit,
  modifier: Modifier = Modifier,
  bottomContentPadding: androidx.compose.ui.unit.Dp = 72.dp,
  avatarContent: (@Composable (String, DengUiIcon?) -> Unit)? = null,
) {
  var activeSheetId by remember { mutableStateOf<String?>(null) }
  var pendingConfirmAction by remember { mutableStateOf<DengUiAction?>(null) }

  fun executeOrConfirm(action: DengUiAction) {
    if (action.confirm != null) {
      pendingConfirmAction = action
    } else {
      action.eventJson?.let(dispatch)
      if (action.dismissSheet) activeSheetId = null
      if (action.openSheet != null) activeSheetId = action.openSheet
    }
  }

  Column(modifier = modifier.fillMaxSize()) {
    if (screen.titleMode == DengUiTitleMode.Inline) {
      TopAppBar(
        title = { Text(screen.title.resolve(resolveText)) },
        colors = TopAppBarDefaults.topAppBarColors(
          containerColor = MaterialTheme.colorScheme.background,
          titleContentColor = MaterialTheme.colorScheme.onBackground,
        ),
      )
    } else {
      CenterAlignedTopAppBar(
        title = { Text(screen.title.resolve(resolveText)) },
        colors = TopAppBarDefaults.topAppBarColors(
          containerColor = MaterialTheme.colorScheme.background,
          titleContentColor = MaterialTheme.colorScheme.onBackground,
        ),
      )
    }

    LazyColumn(
      contentPadding = PaddingValues(
        start = 16.dp,
        end = 16.dp,
        top = 8.dp,
        bottom = bottomContentPadding,
      ),
      verticalArrangement = Arrangement.spacedBy(12.dp),
      modifier = Modifier.fillMaxSize(),
    ) {
      itemsIndexed(screen.sections, key = { _, s -> s.id }) { _, section ->
        DengSemanticSectionView(
          section = section,
          resolveText = resolveText,
          avatarContent = avatarContent,
          onTrigger = ::executeOrConfirm,
        )
      }
    }
  }

  val sheet = activeSheetId?.let { sid -> screen.sheets.firstOrNull { it.id == sid } }
  if (sheet != null) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ModalBottomSheet(
      onDismissRequest = { activeSheetId = null },
      sheetState = sheetState,
      containerColor = MaterialTheme.colorScheme.surfaceContainerLow,
    ) {
      Column(
        verticalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
          .fillMaxWidth()
          .padding(horizontal = 16.dp)
          .padding(bottom = 28.dp),
      ) {
        Text(
          text = sheet.title.resolve(resolveText),
          style = MaterialTheme.typography.titleMedium,
          color = MaterialTheme.colorScheme.onSurface,
        )
        sheet.sections.forEach { sec ->
          DengSemanticSectionView(
            section = sec,
            resolveText = resolveText,
            avatarContent = avatarContent,
            onTrigger = ::executeOrConfirm,
          )
        }
      }
    }
  }

  val confirmAction = pendingConfirmAction
  val confirmCfg = confirmAction?.confirm
  if (confirmAction != null && confirmCfg != null) {
    AlertDialog(
      onDismissRequest = { pendingConfirmAction = null },
      title = { Text(confirmCfg.title.resolve(resolveText)) },
      text = confirmCfg.body?.let { b ->
        { Text(b.resolve(resolveText)) }
      },
      confirmButton = {
        TextButton(
          onClick = {
            pendingConfirmAction = null
            confirmAction.eventJson?.let(dispatch)
            if (confirmAction.dismissSheet) activeSheetId = null
            if (confirmAction.openSheet != null) activeSheetId = confirmAction.openSheet
          },
        ) {
          Text(
            text = confirmCfg.confirmLabel.resolve(resolveText),
            color = if (confirmCfg.destructive) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary,
          )
        }
      },
      dismissButton = {
        TextButton(onClick = { pendingConfirmAction = null }) {
          Text(
            confirmCfg.cancelLabel?.resolve(resolveText)
              ?: resolveText("app.cancel", emptyMap()),
          )
        }
      },
    )
  }
}

@Composable
private fun DengSemanticSectionView(
  section: DengUiSection,
  resolveText: (String, Map<String, String>) -> String,
  avatarContent: (@Composable (String, DengUiIcon?) -> Unit)?,
  onTrigger: (DengUiAction) -> Unit,
) {
  Column(
    verticalArrangement = Arrangement.spacedBy(6.dp),
    modifier = Modifier.fillMaxWidth(),
  ) {
    section.header?.let { hdr ->
      Text(
        text = hdr.resolve(resolveText),
        style = MaterialTheme.typography.labelLarge,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.padding(horizontal = 4.dp),
      )
    }

    val isStandaloneButtonSection = section.items.size == 1 &&
      section.items[0] is DengUiItem.Button
    if (isStandaloneButtonSection) {
      val btn = (section.items[0] as DengUiItem.Button).button
      DengSemanticButtonRow(button = btn, resolveText = resolveText, onTrigger = onTrigger)
    } else {
      Surface(
        shape = RoundedCornerShape(18.dp),
        color = MaterialTheme.colorScheme.surfaceContainerLow,
        modifier = Modifier.fillMaxWidth(),
      ) {
        Column(modifier = Modifier.fillMaxWidth()) {
          section.items.forEachIndexed { idx, item ->
            DengSemanticItemView(
              item = item,
              resolveText = resolveText,
              avatarContent = avatarContent,
              onTrigger = onTrigger,
            )
            if (idx + 1 < section.items.size && item !is DengUiItem.Divider && section.items[idx + 1] !is DengUiItem.Divider) {
              HorizontalDivider(
                color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.5f),
                modifier = Modifier.padding(horizontal = 16.dp),
              )
            }
          }
        }
      }
    }

    section.footer?.let { ftr ->
      Text(
        text = ftr.resolve(resolveText),
        style = MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.padding(horizontal = 4.dp),
      )
    }
  }
}

@Composable
private fun DengSemanticButtonRow(
  button: DengUiButton,
  resolveText: (String, Map<String, String>) -> String,
  onTrigger: (DengUiAction) -> Unit,
  modifier: Modifier = Modifier,
) {
  val label = button.label.resolve(resolveText)
  when (button.role) {
    DengUiButtonRole.Primary -> Button(
      onClick = { onTrigger(button.action) },
      enabled = !button.disabled,
      shape = CircleShape,
      modifier = modifier
        .fillMaxWidth()
        .defaultMinSize(minHeight = 48.dp),
    ) {
      Text(label, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
    DengUiButtonRole.Secondary -> OutlinedButton(
      onClick = { onTrigger(button.action) },
      enabled = !button.disabled,
      shape = CircleShape,
      modifier = modifier
        .fillMaxWidth()
        .defaultMinSize(minHeight = 48.dp),
    ) {
      Text(label, color = MaterialTheme.colorScheme.onSurface, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
    DengUiButtonRole.Destructive -> OutlinedButton(
      onClick = { onTrigger(button.action) },
      enabled = !button.disabled,
      shape = CircleShape,
      modifier = modifier
        .fillMaxWidth()
        .defaultMinSize(minHeight = 48.dp),
    ) {
      Text(label, color = MaterialTheme.colorScheme.error, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
    DengUiButtonRole.Plain -> TextButton(
      onClick = { onTrigger(button.action) },
      enabled = !button.disabled,
      modifier = modifier.defaultMinSize(minHeight = 48.dp),
    ) {
      Text(label)
    }
  }
}

@Composable
private fun DengSemanticItemView(
  item: DengUiItem,
  resolveText: (String, Map<String, String>) -> String,
  avatarContent: (@Composable (String, DengUiIcon?) -> Unit)?,
  onTrigger: (DengUiAction) -> Unit,
) {
  when (item) {
    is DengUiItem.Hero -> {
      val hero = item.hero
      Column(
        verticalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
          .fillMaxWidth()
          .padding(16.dp),
      ) {
        Row(
          verticalAlignment = Alignment.CenterVertically,
          horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
          DengAvatarSlot(hero.avatarSeed, hero.icon, sizeDp = 52, avatarContent = avatarContent)
          Column(modifier = Modifier.weight(1f)) {
            Text(
              text = hero.title.resolve(resolveText),
              style = MaterialTheme.typography.titleMedium,
              color = MaterialTheme.colorScheme.onSurface,
            )
            hero.subtitle?.let { sub ->
              Text(
                text = sub.resolve(resolveText),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
              )
            }
            hero.monoDetail?.let { mono ->
              Text(
                text = mono,
                style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace),
                color = MaterialTheme.colorScheme.onSurfaceVariant,
              )
            }
          }
        }
        if (hero.primaryAction != null || hero.secondaryAction != null) {
          Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
            hero.primaryAction?.let { btn ->
              DengSemanticButtonRow(
                button = btn,
                resolveText = resolveText,
                onTrigger = onTrigger,
                modifier = Modifier.weight(1f),
              )
            }
            hero.secondaryAction?.let { btn ->
              DengSemanticButtonRow(
                button = btn,
                resolveText = resolveText,
                onTrigger = onTrigger,
                modifier = Modifier.weight(1f),
              )
            }
          }
        }
      }
    }

    is DengUiItem.Row -> {
      Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
          .fillMaxWidth()
          .defaultMinSize(minHeight = 48.dp)
          .padding(horizontal = 16.dp, vertical = 12.dp),
      ) {
        if (item.avatarSeed != null || item.icon != null) {
          DengAvatarSlot(item.avatarSeed, item.icon, sizeDp = 36, avatarContent = avatarContent)
        }
        Column(modifier = Modifier.weight(1f)) {
          Text(
            text = item.title.resolve(resolveText),
            style = MaterialTheme.typography.bodyLarge,
            color = item.tone.color(),
          )
          item.subtitle?.let { sub ->
            Text(
              text = sub.resolve(resolveText),
              style = MaterialTheme.typography.bodySmall,
              color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
          }
        }
        item.value?.let { valText ->
          Text(
            text = valText.resolve(resolveText),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
          )
        }
      }
    }

    is DengUiItem.ActionRow -> {
      Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
          .fillMaxWidth()
          .defaultMinSize(minHeight = 52.dp)
          .clickable(enabled = !item.disabled) { onTrigger(item.action) }
          .padding(horizontal = 16.dp, vertical = 12.dp),
      ) {
        if (item.avatarSeed != null || item.icon != null) {
          DengAvatarSlot(item.avatarSeed, item.icon, sizeDp = 36, avatarContent = avatarContent)
        }
        Column(modifier = Modifier.weight(1f)) {
          Text(
            text = item.title.resolve(resolveText),
            style = MaterialTheme.typography.bodyLarge,
            color = item.tone.color(),
          )
          item.subtitle?.let { sub ->
            Text(
              text = sub.resolve(resolveText),
              style = MaterialTheme.typography.bodySmall,
              color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
          }
        }
        item.value?.let { valText ->
          Text(
            text = valText.resolve(resolveText),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
          )
        }
        when (val acc = item.accessory) {
          DengUiAccessory.Empty -> Unit
          DengUiAccessory.Chevron -> Icon(
            imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.onSurfaceVariant,
          )
          DengUiAccessory.Checkmark -> Icon(
            imageVector = Icons.Rounded.CheckCircle,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.primary,
          )
          is DengUiAccessory.Badge -> Text(
            text = acc.text.resolve(resolveText),
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
          )
        }
      }
    }

    is DengUiItem.Toggle -> {
      Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
          .fillMaxWidth()
          .defaultMinSize(minHeight = 52.dp)
          .clickable { onTrigger(item.action) }
          .padding(horizontal = 16.dp, vertical = 8.dp),
      ) {
        Column(modifier = Modifier.weight(1f)) {
          Text(
            text = item.title.resolve(resolveText),
            style = MaterialTheme.typography.bodyLarge,
          )
          item.subtitle?.let { sub ->
            Text(
              text = sub.resolve(resolveText),
              style = MaterialTheme.typography.bodySmall,
              color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
          }
        }
        Switch(checked = item.checked, onCheckedChange = { onTrigger(item.action) })
      }
    }

    is DengUiItem.Picker -> {
      val vertical = LocalDensity.current.fontScale >= 1.3f || item.style == DengUiPickerStyle.Menu
      Column(
        verticalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier
          .fillMaxWidth()
          .padding(16.dp),
      ) {
        if (vertical) {
          item.options.forEach { opt ->
            val selected = opt.value == item.selected
            Row(
              verticalAlignment = Alignment.CenterVertically,
              horizontalArrangement = Arrangement.spacedBy(8.dp),
              modifier = Modifier
                .fillMaxWidth()
                .defaultMinSize(minHeight = 48.dp)
                .clip(RoundedCornerShape(12.dp))
                .clickable { if (!selected) onTrigger(opt.action) }
                .padding(horizontal = 8.dp, vertical = 4.dp),
            ) {
              RadioButton(selected = selected, onClick = null)
              Text(
                text = opt.label.resolve(resolveText),
                style = MaterialTheme.typography.bodyLarge,
                modifier = Modifier.weight(1f),
              )
            }
          }
        } else {
          SingleChoiceSegmentedButtonRow(modifier = Modifier.fillMaxWidth()) {
            item.options.forEachIndexed { idx, opt ->
              val selected = opt.value == item.selected
              SegmentedButton(
                selected = selected,
                onClick = { if (!selected) onTrigger(opt.action) },
                shape = SegmentedButtonDefaults.itemShape(index = idx, count = item.options.size),
              ) {
                Text(
                  text = opt.label.resolve(resolveText),
                  maxLines = 1,
                  overflow = TextOverflow.Ellipsis,
                )
              }
            }
          }
        }
      }
    }

    is DengUiItem.Banner -> {
      val b = item.banner
      Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier
          .fillMaxWidth()
          .padding(horizontal = 16.dp, vertical = 10.dp),
      ) {
        b.icon?.let { ic ->
          Icon(ic.toImageVector(), contentDescription = null, tint = b.tone.color(), modifier = Modifier.size(16.dp))
        }
        Text(
          text = b.text.resolve(resolveText),
          style = MaterialTheme.typography.bodySmall,
          color = b.tone.color(),
          modifier = Modifier.weight(1f),
        )
        b.retryAction?.let { retry ->
          TextButton(onClick = { onTrigger(retry) }) {
            Text(b.retryLabel?.resolve(resolveText) ?: resolveText("app.retry", emptyMap()))
          }
        }
      }
    }

    is DengUiItem.MetricStrip -> {
      Row(
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
          .fillMaxWidth()
          .padding(16.dp),
      ) {
        item.items.forEach { m ->
          Column(modifier = Modifier.weight(1f)) {
            Text(m.label.resolve(resolveText), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(m.value.resolve(resolveText), style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold))
          }
        }
      }
    }

    is DengUiItem.Button -> {
      Box(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
        DengSemanticButtonRow(button = item.button, resolveText = resolveText, onTrigger = onTrigger)
      }
    }

    is DengUiItem.EmptyState -> {
      Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier
          .fillMaxWidth()
          .padding(24.dp),
      ) {
        item.icon?.let { ic ->
          Icon(ic.toImageVector(), contentDescription = null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(32.dp))
        }
        Text(item.title.resolve(resolveText), style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center)
        Text(item.body.resolve(resolveText), style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        item.action?.let { btn ->
          Spacer(modifier = Modifier.height(4.dp))
          DengSemanticButtonRow(button = btn, resolveText = resolveText, onTrigger = onTrigger)
        }
      }
    }

    DengUiItem.Divider -> HorizontalDivider(modifier = Modifier.padding(horizontal = 16.dp))
  }
}

@Composable
private fun DengAvatarSlot(
  seed: String?,
  icon: DengUiIcon?,
  sizeDp: Int,
  avatarContent: (@Composable (String, DengUiIcon?) -> Unit)?,
) {
  if (!seed.isNullOrEmpty() && avatarContent != null) {
    avatarContent(seed, icon)
  } else if (icon != null) {
    Box(
      contentAlignment = Alignment.Center,
      modifier = Modifier
        .size(sizeDp.dp)
        .clip(CircleShape)
        .background(MaterialTheme.colorScheme.surfaceContainerHighest),
    ) {
      Icon(
        imageVector = icon.toImageVector(),
        contentDescription = null,
        tint = MaterialTheme.colorScheme.primary,
        modifier = Modifier.size((sizeDp / 2).dp),
      )
    }
  }
}
