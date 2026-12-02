package com.pocketdev.paynuxagent

import java.io.BufferedReader
import java.io.InputStream
import java.io.InputStreamReader
import java.util.concurrent.TimeUnit

/**
 * Runs `hermes dashboard` as its own long-lived proot process, separate from
 * the gateway. Output lines are reported as "O|<line>" (stdout),
 * "E|<line>" (stderr) and a final "X|exit <code>" when the process ends.
 */
class DashboardManager(
    private val pm: ProcessManager,
    private val onLine: (String) -> Unit,
) {
    @Volatile
    private var process: Process? = null

    fun isRunning(): Boolean = process?.isAlive == true

    /**
     * @param lan false = bind 127.0.0.1 (no login needed), true = bind 0.0.0.0
     *   (Hermes then requires a dashboard auth provider and refuses otherwise).
     */
    fun start(lan: Boolean, port: Int): Boolean {
        require(port in 1024..65535) { "Invalid port" }
        synchronized(this) {
            val existing = process
            if (existing != null && existing.isAlive) return true

            val host = if (lan) "0.0.0.0" else "127.0.0.1"
            val command = "cd /root/hermes-agent && export UV_LINK_MODE=copy && " +
                "exec scripts/run-in-hermes-env python hermes dashboard " +
                "--host $host --port $port --no-open"
            val proc = pm.startProotProcess(command)
            process = proc
            pump(proc.inputStream, "O|")
            pump(proc.errorStream, "E|")
            Thread {
                try {
                    val code = proc.waitFor()
                    onLine("X|exit $code")
                } catch (_: InterruptedException) {
                    // App is shutting down.
                }
                synchronized(this@DashboardManager) {
                    if (process === proc) process = null
                }
            }.apply {
                name = "DashboardWait"
                isDaemon = true
                start()
            }
            return true
        }
    }

    fun stop(): Boolean {
        val proc = synchronized(this) { process }
        if (proc != null) {
            try { proc.destroy() } catch (_: Exception) {}
            try {
                if (!proc.waitFor(3, TimeUnit.SECONDS)) proc.destroyForcibly()
            } catch (_: Exception) {}
        }
        synchronized(this) { process = null }
        // Also stop dashboards left behind by an earlier app process.
        runQuiet(
            "cd /root/hermes-agent && export UV_LINK_MODE=copy && " +
                "exec scripts/run-in-hermes-env python hermes dashboard --stop",
            30,
        )
        return true
    }

    private fun pump(stream: InputStream, prefix: String) {
        Thread {
            try {
                BufferedReader(InputStreamReader(stream)).use { reader ->
                    var line: String?
                    while (reader.readLine().also { line = it } != null) {
                        val l = line ?: continue
                        if (l.contains("proot warning") || l.contains("can't sanitize")) continue
                        if (l.isNotBlank()) onLine(prefix + l)
                    }
                }
            } catch (_: Exception) {
                // Stream closed when the process ends.
            }
        }.apply {
            name = "DashboardReader"
            isDaemon = true
            start()
        }
    }

    /** Runs a short proot command, discarding its output. */
    private fun runQuiet(command: String, timeoutSeconds: Long) {
        try {
            val p = pm.startProotProcess(command)
            for (s in listOf(p.inputStream, p.errorStream)) {
                Thread {
                    try {
                        val buf = ByteArray(4096)
                        while (s.read(buf) >= 0) { /* discard */ }
                    } catch (_: Exception) {}
                }.apply { isDaemon = true; start() }
            }
            if (!p.waitFor(timeoutSeconds, TimeUnit.SECONDS)) p.destroyForcibly()
        } catch (_: Exception) {
            // Best effort cleanup only.
        }
    }
}
