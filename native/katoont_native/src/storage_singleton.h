// SPDX-License-Identifier: MIT
// KaToonTStorage: the engine singleton BackupExclusion calls (ADR-007).
#pragma once

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/variant/string.hpp>

namespace katoont {

bool platform_exclude_from_backup(const char *path);
bool platform_is_excluded_from_backup(const char *path);

class KaToonTStorage : public godot::Object {
	GDCLASS(KaToonTStorage, godot::Object)

protected:
	static void _bind_methods();

public:
	bool exclude_from_backup(const godot::String &path);
	bool is_excluded_from_backup(const godot::String &path);
};

} // namespace katoont
