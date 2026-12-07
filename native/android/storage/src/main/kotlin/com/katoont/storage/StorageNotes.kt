package com.katoont.storage

/**
 * Android backup exclusion (ADR-007) is declared, not coded: the export
 * preset sets android:allowBackup="false" (user_data_backup/allow=false), so
 * the system backs up nothing from the app, and projects live in app-private
 * storage (user://). This object only documents the contract and gives the
 * Godot plugin (PR-06) a function to report it is in force.
 */
object StorageNotes {
    const val BACKUP_ALLOWED = false

    fun backupExcluded(): Boolean = !BACKUP_ALLOWED
}
