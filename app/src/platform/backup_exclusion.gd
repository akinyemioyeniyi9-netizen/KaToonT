class_name BackupExclusion
extends RefCounted
## Keeps project data out of cloud and device backups (ADR-007, KAT-N01).
## iOS: sets NSURLIsExcludedFromBackupKey through the native plugin.
## Android: the no-backup directory and extraction rules are declared in the
## manifest at export time; the plugin only reports they are active.
## Without the plugin (desktop, tests, current CI builds) this is a reported
## no-op, so callers and tests can see that no exclusion was applied.

const PLUGIN_NAME := "KaToonTStorage"


static func is_available() -> bool:
	return Engine.has_singleton(PLUGIN_NAME)


## Returns true only if the platform confirmed the path is excluded.
static func exclude(path: String) -> bool:
	if not is_available():
		return false
	var plugin: Object = Engine.get_singleton(PLUGIN_NAME)
	return bool(plugin.call("exclude_from_backup", ProjectSettings.globalize_path(path)))


static func verify(path: String) -> bool:
	if not is_available():
		return false
	var plugin: Object = Engine.get_singleton(PLUGIN_NAME)
	return bool(plugin.call("is_excluded_from_backup", ProjectSettings.globalize_path(path)))
