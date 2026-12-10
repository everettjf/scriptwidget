package com.everettjf.scriptwidget.ui

import androidx.compose.ui.res.stringResource
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.graphics.Bitmap
import android.os.Bundle
import android.widget.RemoteViews
import androidx.compose.runtime.rememberCoroutineScope
import com.everettjf.scriptwidget.R
import kotlinx.coroutines.launch
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.AddToHomeScreen
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Code
import androidx.compose.material.icons.filled.DarkMode
import androidx.compose.material.icons.filled.ExpandLess
import androidx.compose.material.icons.filled.ExpandMore
import androidx.compose.material.icons.filled.LightMode
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.FilledTonalIconToggleButton
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.SuggestionChip
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.draw.clip
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.AssistChip
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.navigation.NavController
import com.everettjf.scriptwidget.AppServices
import com.everettjf.scriptwidget.InstalledPackage
import com.everettjf.scriptwidget.core.PlatformSupport
import com.everettjf.scriptwidget.core.runtime.ExecutionResult
import com.everettjf.scriptwidget.widget.LargeWidgetProvider
import com.everettjf.scriptwidget.widget.MediumWidgetProvider
import com.everettjf.scriptwidget.widget.SmallWidgetProvider
import com.everettjf.scriptwidget.widget.WidgetBinding
import com.everettjf.scriptwidget.widget.WidgetScheduler

/** Binds a widget the launcher just pinned from the detail screen. */
class WidgetPinnedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AppServices.attach(context.applicationContext)
        val appWidgetId = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        val installation = intent.getStringExtra(EXTRA_INSTALLATION) ?: return
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return
        AppServices.widgets.set(appWidgetId, WidgetBinding(installation, intent.getStringExtra(EXTRA_PARAMETER).orEmpty()))
        // The request is answered; a widget added from the launcher afterwards must ask which package to show.
        AppServices.widgets.takePendingPin()
        WidgetScheduler.refresh(context, intArrayOf(appWidgetId))
    }

    companion object {
        const val EXTRA_INSTALLATION = "installation"
        const val EXTRA_PARAMETER = "parameter"
    }
}

/** Asks the launcher to place a widget of [family] that shows [installed]. [preview] is what the launcher's dialog draws. */
fun pinWidget(context: Context, installed: InstalledPackage, family: String, parameter: String, preview: Bitmap? = null): Boolean {
    val manager = AppWidgetManager.getInstance(context)
    if (!manager.isRequestPinAppWidgetSupported) return false
    val provider = when (family) { "small" -> SmallWidgetProvider::class.java; "large" -> LargeWidgetProvider::class.java; else -> MediumWidgetProvider::class.java }
    // The configuration screen may also open; it binds the same package without asking.
    AppServices.widgets.rememberPendingPin(installed.installation, parameter)
    val callback = Intent(context, WidgetPinnedReceiver::class.java)
        .setData(Uri.parse("scriptwidget-pin://${installed.installation}/${System.currentTimeMillis()}"))
        .putExtra(WidgetPinnedReceiver.EXTRA_INSTALLATION, installed.installation)
        .putExtra(WidgetPinnedReceiver.EXTRA_PARAMETER, parameter)
    val pending = PendingIntent.getBroadcast(context, 0, callback, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE)
    val extras = preview?.let { bitmap ->
        Bundle().apply { putParcelable(AppWidgetManager.EXTRA_APPWIDGET_PREVIEW, RemoteViews(context.packageName, R.layout.widget_gif_frame).apply { setImageViewBitmap(R.id.widget_gif_frame, bitmap) }) }
    }
    return manager.requestPinAppWidget(ComponentName(context, provider), extras, pending)
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun DetailScreen(navigation: NavController, name: String) {
    val context = LocalContext.current
    var installed by remember { mutableStateOf(AppServices.library.find(name)) }
    val item = installed
    if (item == null) { Text("This widget is no longer installed.", Modifier.padding(32.dp)); return }

    var family by remember { mutableStateOf("medium") }
    var dark by remember { mutableStateOf<Boolean?>(null) }
    var parameter by remember { mutableStateOf("") }
    var revision by remember { mutableIntStateOf(0) }
    var result by remember { mutableStateOf<ExecutionResult?>(null) }
    var menu by remember { mutableStateOf(false) }
    var rename by remember { mutableStateOf(false) }
    var confirmDelete by remember { mutableStateOf(false) }
    var advanced by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val useDark = dark ?: isSystemInDarkTheme()
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { installed = AppServices.library.find(name); revision += 1 }
    val exporter = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/zip")) { uri ->
        if (uri != null) runCatching { context.contentResolver.openOutputStream(uri)?.use { AppServices.library.exportArchive(item.name, it) } }
            .onFailure { Toast.makeText(context, it.message ?: "Export failed", Toast.LENGTH_LONG).show() }
    }

    Scaffold(topBar = {
        TopAppBar(
            title = { Text(item.displayName, maxLines = 1) },
            navigationIcon = { IconButton(onClick = { navigation.popBackStack() }) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Back") } },
            actions = {
                IconButton(onClick = { menu = true }) { Icon(Icons.Default.MoreVert, "More") }
                DropdownMenu(menu, onDismissRequest = { menu = false }) {
                    DropdownMenuItem(text = { Text("Rename") }, onClick = { menu = false; rename = true })
                    DropdownMenuItem(text = { Text("Duplicate") }, onClick = {
                        menu = false
                        runCatching { forkPackage(item) }.onSuccess { navigation.navigate("package/${Uri.encode(it.name)}") { popUpTo("home") } }
                            .onFailure { Toast.makeText(context, it.message ?: "Could not duplicate", Toast.LENGTH_LONG).show() }
                    })
                    DropdownMenuItem(text = { Text("Export .swt") }, onClick = { menu = false; exporter.launch("${item.name}.swt") })
                    DropdownMenuItem(text = { Text("Delete") }, onClick = { menu = false; confirmDelete = true })
                }
            },
        )
    }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            WidgetPreview(item.files, item.installation, family, useDark, parameter = parameter, buildDirectory = item.buildDirectory, revision = revision) { result = it }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                SingleChoiceSegmentedButtonRow {
                    val sizes = listOf("small", "medium", "large")
                    sizes.forEachIndexed { index, size ->
                        SegmentedButton(selected = family == size, onClick = { family = size }, shape = SegmentedButtonDefaults.itemShape(index, sizes.size), icon = {}) {
                            Text(size.replaceFirstChar { it.uppercase() })
                        }
                    }
                }
                FilledTonalIconToggleButton(checked = useDark, onCheckedChange = { dark = it }) {
                    Icon(if (useDark) Icons.Default.DarkMode else Icons.Default.LightMode, if (useDark) "Preview in light mode" else "Preview in dark mode")
                }
            }
            if (item.description.isNotEmpty()) Text(item.description, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.fillMaxWidth())
            Button(onClick = {
                scope.launch {
                    // The launcher's dialog shows the widget itself instead of the app icon.
                    val preview = renderPreview(item.files, item.installation, family, useDark, parameter, item.buildDirectory, 1.5f).bitmap
                    if (!pinWidget(context, item, family, parameter, preview)) Toast.makeText(context, PIN_FALLBACK, Toast.LENGTH_LONG).show()
                }
            }, modifier = Modifier.fillMaxWidth()) {
                Icon(Icons.Default.AddToHomeScreen, null, Modifier.size(18.dp))
                Text("Add to home screen", Modifier.padding(start = 8.dp))
            }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                FilledTonalButton(onClick = { navigation.navigate("editor/${Uri.encode(item.name)}") }, modifier = Modifier.weight(1f)) {
                    Icon(Icons.Default.Code, null, Modifier.size(18.dp))
                    Text("Edit code", Modifier.padding(start = 8.dp))
                }
                FilledTonalButton(onClick = { navigation.navigate("ai/${Uri.encode(item.name)}") }, modifier = Modifier.weight(1f)) {
                    Icon(Icons.Default.AutoAwesome, null, Modifier.size(18.dp))
                    Text(stringResource(R.string.ai_improve), Modifier.padding(start = 8.dp), maxLines = 1)
                }
            }
            // Settings 1.0: the form drawn from widget.json; `$settings` reads what it saves.
            SettingsSection(item.installation, item.manifest, onSaved = {
                revision += 1
                WidgetScheduler.refreshPackage(context, item.installation)
            }, onEditCode = { record ->
                runCatching { forkPackage(item, record) }
                    .onSuccess { copy -> navigation.navigate("package/${Uri.encode(copy.name)}") { popUpTo("home") }; navigation.navigate("editor/${Uri.encode(copy.name)}") }
                    .onFailure { Toast.makeText(context, it.message ?: "Could not duplicate", Toast.LENGTH_LONG).show() }
            }, files = item.files)
            // A parameter is passed to the script as $getenv("widget-param"); most widgets do not read one.
            Column(Modifier.fillMaxWidth()) {
                Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).clickable { advanced = !advanced }.padding(vertical = 8.dp, horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("Widget parameter", style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
                    if (parameter.isNotEmpty() && !advanced) Text(parameter, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, modifier = Modifier.padding(end = 8.dp).widthIn(max = 140.dp))
                    Icon(if (advanced) Icons.Default.ExpandLess else Icons.Default.ExpandMore, if (advanced) "Hide" else "Show")
                }
                if (advanced) {
                    Text("Optional text handed to the script, so one widget can be placed several times with different settings, such as a city or a ticker.",
                        style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(horizontal = 4.dp))
                    OutlinedTextField(parameter, { parameter = it.take(4096) }, singleLine = true, placeholder = { Text("None") }, modifier = Modifier.fillMaxWidth().padding(top = 8.dp))
                }
            }

            val unsupported = remember(item.installation, revision) { PlatformSupport.unsupported(item.manifest, item.files) }
            if (unsupported.isNotEmpty()) Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.tertiaryContainer), modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("Not supported on Android", style = MaterialTheme.typography.titleSmall)
                    for (line in unsupported) Text("• $line", style = MaterialTheme.typography.bodySmall)
                }
            }
            if (item.permissions.isNotEmpty()) Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text("This widget can use", style = MaterialTheme.typography.titleSmall)
                FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    for (permission in item.permissions) SuggestionChip(onClick = {}, label = { Text(permission) })
                }
            }
            result?.let { execution ->
                val error = execution.error
                if (error != null || execution.logs.isNotEmpty()) Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(if (error != null) "Error" else "Console", style = MaterialTheme.typography.titleSmall)
                        if (error != null) Text("[${error.kind}] ${error.message}", color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall, fontFamily = FontFamily.Monospace)
                        for (log in execution.logs.takeLast(40)) Text(log.message, style = MaterialTheme.typography.bodySmall, fontFamily = FontFamily.Monospace,
                            color = if (log.level == "error") MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurface)
                    }
                }
                Text("Ran in ${execution.elapsedMilliseconds} ms", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }

    if (rename) NameDialog(stringResource(R.string.name_dialog_rename), item.name, onDismiss = { rename = false }) { newName ->
        rename = false
        runCatching { AppServices.library.rename(item.name, newName) }
            .onSuccess { navigation.navigate("package/${Uri.encode(it.name)}") { popUpTo("home") } }
            .onFailure { Toast.makeText(context, it.message ?: "Could not rename", Toast.LENGTH_LONG).show() }
    }
    if (confirmDelete) AlertDialog(
        onDismissRequest = { confirmDelete = false }, title = { Text("Delete ${item.displayName}?") },
        text = { Text("The package and its saved data are removed from this device. Widgets showing it will ask you to choose another.") },
        confirmButton = { TextButton(onClick = {
            confirmDelete = false
            runCatching { AppServices.library.delete(item.name); AppServices.runtime.storage.clear(item.installation); com.everettjf.scriptwidget.ai.AiServices.conversations(context).deleteForPackage(item.installation) }
            // Grants, snapshots and scheduled reminders belong to the installation and go with it.
            runCatching { com.everettjf.scriptwidget.SystemModules.retireInstallation(context, item.installation) }
            runCatching { com.everettjf.scriptwidget.actions.SurfaceHooks.onPackageDeleted(context, item.installation) }
            WidgetScheduler.refreshPackage(context, item.installation)
            navigation.popBackStack("home", false)
        }) { Text("Delete") } },
        dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Cancel") } },
    )
}
