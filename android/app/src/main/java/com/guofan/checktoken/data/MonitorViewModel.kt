package com.guofan.checktoken.data

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import com.guofan.checktoken.worker.RefreshWorker
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.concurrent.TimeUnit

class MonitorViewModel(application: Application) : AndroidViewModel(application) {
    private val repository = MonitorRepository(application)
    private val _state = MutableStateFlow(
        MonitorState(
            accounts = repository.loadAccounts(),
            snapshots = repository.loadSnapshots(),
            dailyUsage = repository.loadUsage(),
            autoRefresh = repository.autoRefresh(),
            intervalMinutes = repository.intervalMinutes().toInt()
        )
    )
    val state: StateFlow<MonitorState> = _state.asStateFlow()

    init { configureWork(_state.value.autoRefresh, _state.value.intervalMinutes) }

    suspend fun addAccount(provider: Provider, alias: String, kind: CredentialKind, region: Region, secret: String): Boolean {
        val cleanAlias = alias.trim().ifBlank { provider.title }
        val account = MonitoredAccount(provider = provider, alias = cleanAlias, kind = kind, region = region)
        _state.value = _state.value.copy(saving = true, notice = "正在测试 API Key…")
        return try {
            val result = withContext(Dispatchers.IO) { ProviderClient.fetch(account, secret.trim()) }
            withContext(Dispatchers.IO) { repository.vault.put(account.id, secret.trim()) }
            val snapshots = _state.value.snapshots + (account.id to AccountSnapshot(result.metrics, System.currentTimeMillis(), warning = result.warning))
            val usage = if (result.dailyUsage.isNotEmpty()) _state.value.dailyUsage + (account.id to result.dailyUsage) else _state.value.dailyUsage
            val accounts = _state.value.accounts + account
            repository.saveAccounts(accounts)
            repository.saveSnapshots(snapshots)
            repository.saveUsage(usage)
            _state.value = _state.value.copy(accounts = accounts, snapshots = snapshots, dailyUsage = usage, saving = false, notice = "${provider.title} 已连接")
            true
        } catch (error: Exception) {
            _state.value = _state.value.copy(saving = false, notice = error.message ?: "连接测试失败")
            false
        }
    }

    fun refreshAll() {
        if (_state.value.refreshing || _state.value.accounts.isEmpty()) return
        viewModelScope.launch {
            val before = _state.value
            _state.value = before.copy(refreshing = true, notice = null)
            val (snapshots, usage) = withContext(Dispatchers.IO) {
                repository.refreshAll(before.accounts, before.snapshots, before.dailyUsage)
            }
            _state.value = _state.value.copy(
                snapshots = snapshots,
                dailyUsage = repository.pruneUsage(usage),
                refreshing = false,
                notice = "已刷新 ${before.accounts.size} 个账号"
            )
        }
    }

    fun refreshOne(id: String) {
        if (_state.value.refreshing) return
        viewModelScope.launch {
            val before = _state.value
            val account = before.accounts.firstOrNull { it.id == id } ?: return@launch
            _state.value = before.copy(refreshing = true, notice = null)
            val snapshotAndUsage = withContext(Dispatchers.IO) {
                repository.refreshAll(listOf(account), before.snapshots, before.dailyUsage)
            }
            _state.value = before.copy(
                snapshots = snapshotAndUsage.first,
                dailyUsage = snapshotAndUsage.second,
                refreshing = false,
                notice = "${account.alias} 已刷新"
            )
        }
    }

    fun deleteAccount(account: MonitoredAccount) {
        val accounts = _state.value.accounts.filterNot { it.id == account.id }
        val snapshots = _state.value.snapshots - account.id
        val usage = _state.value.dailyUsage - account.id
        repository.vault.remove(account.id)
        repository.saveAccounts(accounts)
        repository.saveSnapshots(snapshots)
        repository.saveUsage(usage)
        _state.value = _state.value.copy(accounts = accounts, snapshots = snapshots, dailyUsage = usage, notice = "账号已删除")
    }

    fun setRefresh(enabled: Boolean, minutes: Int = _state.value.intervalMinutes) {
        repository.saveRefresh(enabled, minutes.toLong())
        configureWork(enabled, minutes)
        _state.value = _state.value.copy(autoRefresh = enabled, intervalMinutes = minutes, notice = null)
    }

    private fun configureWork(enabled: Boolean, minutes: Int) {
        val manager = WorkManager.getInstance(getApplication())
        if (!enabled) {
            manager.cancelUniqueWork(RefreshWorker.WORK_NAME)
            return
        }
        val request = PeriodicWorkRequestBuilder<RefreshWorker>(minutes.coerceAtLeast(15).toLong(), TimeUnit.MINUTES)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .build()
        manager.enqueueUniquePeriodicWork(RefreshWorker.WORK_NAME, ExistingPeriodicWorkPolicy.UPDATE, request)
    }
}
