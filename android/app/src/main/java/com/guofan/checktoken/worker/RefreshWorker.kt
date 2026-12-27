package com.guofan.checktoken.worker

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import com.guofan.checktoken.data.MonitorRepository
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

class RefreshWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        val repository = MonitorRepository(applicationContext)
        val accounts = repository.loadAccounts()
        if (accounts.isEmpty()) return Result.success()
        return try {
            val (snapshots, _) = withContext(Dispatchers.IO) {
                repository.refreshAll(accounts, repository.loadSnapshots(), repository.loadUsage())
            }
            val failed = accounts.count { snapshots[it.id]?.error != null }
            if (failed == accounts.size) Result.retry() else Result.success()
        } catch (_: Exception) {
            Result.retry()
        }
    }

    companion object { const val WORK_NAME = "checktoken-periodic-refresh" }
}
