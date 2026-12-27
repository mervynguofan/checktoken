package com.guofan.checktoken.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.guofan.checktoken.data.MonitorRepository
import com.guofan.checktoken.data.MonitoredAccount
import com.guofan.checktoken.ui.WidgetConfigTheme

class WidgetConfigureActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val widgetId = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }
        setResult(Activity.RESULT_CANCELED, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
        val accounts = MonitorRepository(this).loadAccounts()
        val prefs = getSharedPreferences("widget_preferences", MODE_PRIVATE)
        val initial = prefs.getString("selected_$widgetId", "all") ?: "all"
        setContent {
            WidgetConfigTheme {
                WidgetConfigScreen(accounts, initial) { selected ->
                    prefs.edit().putString("selected_$widgetId", selected).apply()
                    CheckTokenWidgetProvider.refresh(this)
                    setResult(Activity.RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
                    finish()
                }
            }
        }
    }
}

@Composable
private fun WidgetConfigScreen(accounts: List<MonitoredAccount>, initial: String, onSave: (String) -> Unit) {
    var selected by remember { mutableStateOf(initial) }
    Column(Modifier.fillMaxSize().padding(22.dp)) {
        Text("配置 CheckToken 小组件", fontSize = 23.sp, color = Color.White)
        Spacer(Modifier.height(8.dp))
        Text("选择显示范围。全部账号模式最多展示前两个账号。", fontSize = 13.sp, color = Color(0xFF94A2B7))
        Spacer(Modifier.height(20.dp))
        WidgetChoice("全部账号", "all", selected) { selected = it }
        accounts.forEach { account ->
            WidgetChoice("${account.provider.title} · ${account.alias}", account.id, selected) { selected = it }
        }
        Spacer(Modifier.weight(1f))
        Button(onClick = { onSave(selected) }, modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(15.dp)) {
            Text("保存小组件")
        }
    }
}

@Composable
private fun WidgetChoice(title: String, value: String, selected: String, onSelect: (String) -> Unit) {
    Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF111A29)), shape = RoundedCornerShape(14.dp), modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp).clickable { onSelect(value) }) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            RadioButton(selected == value, onClick = { onSelect(value) })
            Text(title, color = Color.White, modifier = Modifier.weight(1f))
        }
    }
}
