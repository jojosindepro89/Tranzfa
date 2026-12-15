package com.tranzfa.app.tranzfa_bank

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Environment
import android.provider.MediaStore
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import java.util.concurrent.atomic.AtomicBoolean
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    companion object {
        private const val BIOMETRIC_CHANNEL = "com.tranzfa.app/biometrics"
        private const val VAULT_CHANNEL = "com.tranzfa.app/secure_vault"
        private const val PDF_CHANNEL = "com.tranzfa.app/pdf"
        private const val VAULT_PREFS = "tranzfa_secure_vault"
        private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
        private const val KEY_ALIAS = "tranzfa_device_vault_aes"
        private const val AES_GCM_TRANSFORMATION = "AES/GCM/NoPadding"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(false)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "tranzfa_updates",
                getString(R.string.notification_channel_name),
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = getString(R.string.notification_channel_description)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BIOMETRIC_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canAuthenticate" -> result.success(canAuthenticateBiometrics())
                    "authenticate" -> {
                        val reason = call.argument<String>("reason")
                            ?: "Verify your biometrics to continue in Tranzfa"
                        authenticateBiometrics(reason, result)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VAULT_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "readAll" -> result.success(readVault())
                    "write" -> {
                        @Suppress("UNCHECKED_CAST")
                        val values = call.arguments as? Map<String, Any?> ?: emptyMap()
                        writeVault(values)
                        result.success(true)
                    }
                    "clearAccount" -> {
                        clearVaultAccount()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PDF_CHANNEL)
            .setMethodCallHandler { call, result ->
                val bytes = call.argument<ByteArray>("bytes")
                val rawName = call.argument<String>("fileName") ?: "Tranzfa_Invoice.pdf"
                val title = call.argument<String>("title") ?: "Tranzfa Invoice PDF"
                val safeName = rawName.replace(Regex("[^A-Za-z0-9._-]"), "_")
                when (call.method) {
                    "sharePdf" -> {
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(sharePdfBytes(bytes, safeName, title))
                    }
                    "openPdf" -> {
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(openPdfBytes(bytes, safeName, title))
                    }
                    "savePdf" -> {
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        result.success(savePdfToDownloads(bytes, safeName))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun writeCachePdfFile(bytes: ByteArray, safeName: String): File {
        val dir = File(cacheDir, "pdfs")
        if (!dir.exists()) dir.mkdirs()
        val outFile = File(dir, safeName)
        outFile.writeBytes(bytes)
        return outFile
    }

    private fun sharePdfBytes(bytes: ByteArray, safeName: String, title: String): Boolean {
        return try {
            val file = writeCachePdfFile(bytes, safeName)
            val uri = FileProvider.getUriForFile(this, "$packageName.tranzfa.pdfprovider", file)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "application/pdf"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, title)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(intent, title))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openPdfBytes(bytes: ByteArray, safeName: String, title: String): Boolean {
        return try {
            val file = writeCachePdfFile(bytes, safeName)
            val uri = FileProvider.getUriForFile(this, "$packageName.tranzfa.pdfprovider", file)
            val viewIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/pdf")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NO_HISTORY)
            }
            if (viewIntent.resolveActivity(packageManager) != null) {
                startActivity(Intent.createChooser(viewIntent, title))
                true
            } else {
                sharePdfBytes(bytes, safeName, title)
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun savePdfToDownloads(bytes: ByteArray, safeName: String): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                    put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
                    put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/Tranzfa")
                    put(MediaStore.Downloads.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: return null
                contentResolver.openOutputStream(uri)?.use { stream ->
                    stream.write(bytes)
                }
                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
                "Downloads/Tranzfa/$safeName"
            } else {
                val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: filesDir
                if (!dir.exists()) dir.mkdirs()
                val outFile = File(dir, safeName)
                outFile.writeBytes(bytes)
                outFile.absolutePath
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun getOrCreateVaultKey(): SecretKey? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        val keyStore = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        val existing = keyStore.getKey(KEY_ALIAS, null) as? SecretKey
        if (existing != null) return existing
        val keyGenerator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            KEYSTORE_PROVIDER
        )
        keyGenerator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return keyGenerator.generateKey()
    }

    private fun encryptVaultSecret(plaintext: String): String {
        val secretKey = getOrCreateVaultKey() ?: return ""
        val cipher = Cipher.getInstance(AES_GCM_TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, secretKey)
        val iv = Base64.encodeToString(cipher.iv, Base64.NO_WRAP)
        val encrypted = Base64.encodeToString(
            cipher.doFinal(plaintext.toByteArray(Charsets.UTF_8)),
            Base64.NO_WRAP
        )
        return "$iv:$encrypted"
    }

    private fun decryptVaultSecret(payload: String?): String? {
        if (payload.isNullOrBlank() || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        val parts = payload.split(":", limit = 2)
        if (parts.size != 2) return null
        return try {
            val secretKey = getOrCreateVaultKey() ?: return null
            val iv = Base64.decode(parts[0], Base64.NO_WRAP)
            val encrypted = Base64.decode(parts[1], Base64.NO_WRAP)
            val cipher = Cipher.getInstance(AES_GCM_TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, secretKey, GCMParameterSpec(128, iv))
            String(cipher.doFinal(encrypted), Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }

    private fun readVault(): Map<String, Any?> {
        val prefs = getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE)
        val encryptedPass = prefs.getString("saved_password_enc", null)
        val decryptedPass = decryptVaultSecret(encryptedPass)
        if (encryptedPass != null && decryptedPass == null) {
            prefs.edit().remove("saved_password_enc").apply()
        }
        return mapOf(
            "deviceId" to prefs.getString("device_id", null),
            "credentialId" to prefs.getString("credential_id", null),
            "hasAccount" to prefs.getBoolean("has_account", false),
            "savedIdentifier" to prefs.getString("saved_identifier", null),
            "savedFullName" to prefs.getString("saved_full_name", null),
            "savedPassword" to decryptedPass,
            "biometricsEnabled" to prefs.getBoolean("biometrics_enabled", true),
            "isPinSet" to prefs.getBoolean("pin_set", false)
        )
    }

    private fun writeVault(values: Map<String, Any?>) {
        val prefs = getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE)
        val editor = prefs.edit()
        if (values.containsKey("deviceId")) {
            val v = values["deviceId"] as? String
            if (v.isNullOrBlank()) editor.remove("device_id") else editor.putString("device_id", v)
        }
        if (values.containsKey("credentialId")) {
            val v = values["credentialId"] as? String
            if (v.isNullOrBlank()) editor.remove("credential_id") else editor.putString("credential_id", v)
        }
        if (values.containsKey("hasAccount")) {
            editor.putBoolean("has_account", values["hasAccount"] == true)
        }
        if (values.containsKey("savedIdentifier")) {
            val v = values["savedIdentifier"] as? String
            if (v.isNullOrBlank()) editor.remove("saved_identifier") else editor.putString("saved_identifier", v)
        }
        if (values.containsKey("savedFullName")) {
            val v = values["savedFullName"] as? String
            if (v.isNullOrBlank()) editor.remove("saved_full_name") else editor.putString("saved_full_name", v)
        }
        if (values.containsKey("savedPassword")) {
            val v = values["savedPassword"] as? String
            if (v.isNullOrEmpty()) {
                editor.remove("saved_password_enc")
            } else {
                val enc = encryptVaultSecret(v)
                if (enc.isNotEmpty()) editor.putString("saved_password_enc", enc)
            }
        }
        if (values.containsKey("biometricsEnabled")) {
            editor.putBoolean("biometrics_enabled", values["biometricsEnabled"] == true)
        }
        if (values.containsKey("isPinSet")) {
            editor.putBoolean("pin_set", values["isPinSet"] == true)
        }
        editor.apply()
    }

    private fun clearVaultAccount() {
        val prefs = getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE)
        prefs.edit()
            .remove("has_account")
            .remove("saved_identifier")
            .remove("saved_full_name")
            .remove("saved_password_enc")
            .remove("pin_set")
            .apply()
    }

    private fun canAuthenticateBiometrics(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val manager = getSystemService(BiometricManager::class.java) ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            manager.canAuthenticate(
                BiometricManager.Authenticators.BIOMETRIC_STRONG or
                    BiometricManager.Authenticators.BIOMETRIC_WEAK
            ) == BiometricManager.BIOMETRIC_SUCCESS
        } else {
            @Suppress("DEPRECATION")
            manager.canAuthenticate() == BiometricManager.BIOMETRIC_SUCCESS
        }
    }

    private fun authenticateBiometrics(reason: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            result.success(false)
            return
        }
        val replied = AtomicBoolean(false)
        fun complete(success: Boolean) {
            if (replied.compareAndSet(false, true)) {
                runOnUiThread { result.success(success) }
            }
        }

        val cancellationSignal = CancellationSignal()
        val builder = BiometricPrompt.Builder(this)
            .setTitle("Tranzfa Security Verification")
            .setSubtitle(reason)
            .setNegativeButton("Use Password", mainExecutor) { _, _ ->
                complete(false)
            }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            builder.setConfirmationRequired(true)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.setAllowedAuthenticators(
                BiometricManager.Authenticators.BIOMETRIC_STRONG or
                    BiometricManager.Authenticators.BIOMETRIC_WEAK
            )
        }

        builder.build().authenticate(
            cancellationSignal,
            mainExecutor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult?) {
                    super.onAuthenticationSucceeded(authResult)
                    complete(true)
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                    super.onAuthenticationError(errorCode, errString)
                    complete(false)
                }

                override fun onAuthenticationFailed() {
                    super.onAuthenticationFailed()
                }
            }
        )
    }
}
